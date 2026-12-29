from decimal import Decimal
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Response, UploadFile
from pydantic import BaseModel, Field
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session
from . import trust
from .core import (
    AUDIENCE_SELLER_WEB,
    clear_session_cookies,
    db,
    hasher,
    notify,
    push,
    seller_web_user,
    set_session_cookies,
    token,
)
from .location import update_area
from .models import Boost, Follow, Listing, ListingPhoto, Message, Review, User, Verification

router = APIRouter(prefix="/api/v1/seller")


class SellerLoginIn(BaseModel):
    username: str
    password: str


class ListingIn(BaseModel):
    name: str = Field(min_length=2)
    price: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    category: str
    description: str = ""


class BoostIn(BaseModel):
    listing_id: int
    amount: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    reference: str = Field(min_length=4)


class TextIn(BaseModel):
    text: str = Field(min_length=1, max_length=1000)


class AreaIn(BaseModel):
    location: str = Field(min_length=2, max_length=80)


def _seller_profile(u: User) -> dict:
    return {
        "id": u.id,
        "username": u.username,
        "location": u.location,
        "picture": u.picture,
        "verified": u.verified,
        "phone": u.phone,
    }


def _item(l: Listing, u: User) -> dict:
    return {
        "id": l.id,
        "name": l.name,
        "price": float(l.price),
        "category": l.category,
        "description": l.description,
        "photo": l.photo,
        "status": l.status,
        "seller_id": u.id,
        "seller": u.username,
        "area": u.location,
        "verified": u.verified,
    }


@router.post("/auth/login")
def seller_login(d: SellerLoginIn, response: Response, s: Session = Depends(db)):
    u = s.scalar(select(User).where(User.username == d.username.strip().lower()))
    try:
        if not u:
            raise ValueError("missing")
        hasher.verify(u.password, d.password)
    except Exception:
        raise HTTPException(401, "Wrong username or password")
    if u.suspended:
        raise HTTPException(403, "Account suspended")
    jwt_tok = token(u.id, audience=AUDIENCE_SELLER_WEB, minutes=720)
    csrf = set_session_cookies(response, "buddy_seller", jwt_tok, max_age=43200)
    return {"user": _seller_profile(u), "csrf_token": csrf}


@router.post("/auth/logout")
def seller_logout(response: Response):
    clear_session_cookies(response, "buddy_seller")
    return {"ok": True}


@router.get("/me")
def seller_me(u: User = Depends(seller_web_user)):
    return _seller_profile(u)


@router.get("/shop")
def my_shop(u: User = Depends(seller_web_user), s: Session = Depends(db)):
    rows = s.scalars(
        select(Listing)
        .where(Listing.seller_id == u.id, Listing.status != "deleted")
        .order_by(Listing.id.desc())
    )
    boosts = {
        b.listing_id: {"status": b.status, "ends": b.ends.isoformat() if b.ends else None}
        for b in s.scalars(select(Boost).join(Listing, Listing.id == Boost.listing_id).where(Listing.seller_id == u.id))
    }
    return {
        **_seller_profile(u),
        "sales": trust.good_sales(s, u.id),
        "rating": float(s.scalar(select(func.avg(Review.stars)).where(Review.seller_id == u.id)) or 0),
        "followers": s.scalar(select(func.count()).select_from(Follow).where(Follow.shop_id == u.id)) or 0,
        "listings": [{**_item(l, u), "boost": boosts.get(l.id)} for l in rows],
    }


@router.post("/listings")
def create_listing(d: ListingIn, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    if not u.phone:
        raise HTTPException(403, "Selling needs an account with a verified phone number")
    active = s.scalar(
        select(func.count()).select_from(Listing).where(Listing.seller_id == u.id, Listing.status.not_in(["sold", "deleted", "draft"]))
    )
    if trust.good_sales(s, u.id) < trust.TRUSTED and active >= trust.LIMIT:
        raise HTTPException(403, f"New sellers can have {trust.LIMIT} listings")
    l = Listing(seller_id=u.id, status="draft", **d.model_dump())
    s.add(l)
    s.commit()
    return _item(l, u)


@router.post("/listings/{lid}/photo")
def upload_photo(lid: int, file: UploadFile, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    l = s.get(Listing, lid)
    if not l or l.seller_id != u.id or l.status != "draft":
        raise HTTPException(404, "Draft listing not found")
    path, digest = trust.image(file, "uploads")
    s.add(ListingPhoto(listing_id=lid, path="/" + path, hash=digest))
    l.photo = l.photo or "/" + path
    s.commit()
    return {"photo": l.photo}


@router.post("/listings/{lid}/submit")
def submit_listing(lid: int, bg: BackgroundTasks, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    l = s.get(Listing, lid)
    if not l or l.seller_id != u.id or l.status != "draft":
        raise HTTPException(404, "Draft not found")
    if s.scalar(select(func.count()).select_from(ListingPhoto).where(ListingPhoto.listing_id == lid)) < 3:
        raise HTTPException(422, "Add at least 3 photos")
    if trust.good_sales(s, u.id) >= trust.TRUSTED and not trust.flags(s, l):
        trust.publish(s, bg, l, u)
    else:
        l.status = "pending"
    s.commit()
    return {"status": l.status}


@router.patch("/listings/{lid}/status/{status}")
def set_status(lid: int, status: str, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    if status not in ("available", "sold", "deleted"):
        raise HTTPException(422, "Unknown status")
    l = s.get(Listing, lid)
    if not l or l.seller_id != u.id or l.status == "deleted":
        raise HTTPException(404, "Listing not found")
    if (status == "available" and l.status != "sold") or (status == "sold" and l.status != "available"):
        raise HTTPException(422, "This listing needs to be approved first")
    l.status = status
    s.commit()
    return {"id": l.id, "status": l.status}


@router.post("/boosts")
def request_boost(d: BoostIn, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    l = s.get(Listing, d.listing_id)
    if not l or l.seller_id != u.id or l.status == "deleted":
        raise HTTPException(404, "Listing not found")
    b = Boost(listing_id=d.listing_id, amount=d.amount, reference=d.reference.strip())
    s.add(b)
    s.commit()
    return {"id": b.id, "status": b.status}


@router.get("/chats")
def seller_inbox(u: User = Depends(seller_web_user), s: Session = Depends(db)):
    q = select(Message).where(or_(Message.sender_id == u.id, Message.receiver_id == u.id)).order_by(Message.id.desc())
    last = {}
    for m in s.scalars(q):
        other = m.receiver_id if m.sender_id == u.id else m.sender_id
        last.setdefault(other, m.text)
    return [{"id": i, "username": s.get(User, i).username, "last": t} for i, t in last.items()]


@router.get("/chats/{other}")
def seller_chat_history(other: int, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    a = (Message.sender_id == u.id) & (Message.receiver_id == other)
    b = (Message.sender_id == other) & (Message.receiver_id == u.id)
    return [{"text": m.text, "mine": m.sender_id == u.id} for m in s.scalars(select(Message).where(or_(a, b)).order_by(Message.id))]


@router.post("/chats/{other}")
def seller_chat_send(other: int, d: TextIn, bg: BackgroundTasks, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    if other == u.id or not s.get(User, other):
        raise HTTPException(404, "User not found")
    s.add(Message(sender_id=u.id, receiver_id=other, text=d.text))
    notify(s, bg, other, f"New message from {u.username}")
    bg.add_task(push, other, {"type": "message", "from": u.id})
    s.commit()
    return {"ok": True}


@router.patch("/area")
def update_seller_area(d: AreaIn, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    update_area(u, d.location)
    s.commit()
    return _seller_profile(u)


@router.post("/verification")
def submit_verification(selfie: UploadFile, nrc: UploadFile, u: User = Depends(seller_web_user), s: Session = Depends(db)):
    if u.verified or s.scalar(select(Verification.id).where(Verification.user_id == u.id, Verification.status == "pending")):
        raise HTTPException(409, "Already verified or waiting for review")
    s.add(
        Verification(
            user_id=u.id,
            selfie=trust.image(selfie, "private", encrypt=True)[0],
            nrc=trust.image(nrc, "private", encrypt=True)[0],
        )
    )
    s.commit()
    return {"status": "pending"}
