import hashlib, secrets, uuid
from datetime import datetime, timedelta
from decimal import Decimal
from pathlib import Path
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Response, UploadFile
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field
from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session
from .core import admin, db, me, notify, settings
from .crypto import decrypt_bytes, encrypt_bytes
from .models import *

router = APIRouter()
TRUSTED, LIMIT = 3, 5  # good sales needed, listing limit until then

def image(file: UploadFile, folder: str, encrypt: bool = False):
    data = file.file.read(5_000_001)
    ext = "jpg" if data[:3] == b"\xff\xd8\xff" else "png" if data[:4] == b"\x89PNG" else None
    if not ext or len(data) > 5_000_000:
        raise HTTPException(422, "Use a JPG or PNG under 5 MB")
    Path(folder).mkdir(exist_ok=True)
    path = f"{folder}/{uuid.uuid4().hex}.{ext}"
    Path(path).write_bytes(encrypt_bytes(data, settings.jwt_secret) if encrypt else data)
    return path, hashlib.sha256(data).hexdigest()

def read_private_image(path: str) -> Response:
    raw = Path(path).read_bytes()
    plain = decrypt_bytes(raw, settings.jwt_secret)
    media = "image/png" if path.lower().endswith(".png") else "image/jpeg"
    return Response(content=plain, media_type=media)

def good_sales(s, uid):
    return s.scalar(select(func.count()).select_from(Review).where(Review.seller_id == uid, Review.stars >= 4))

def flags(s, l):
    out = []
    mine = select(ListingPhoto.hash).where(ListingPhoto.listing_id == l.id)
    if s.scalar(select(ListingPhoto.id).join(Listing, Listing.id == ListingPhoto.listing_id)
                .where(ListingPhoto.hash.in_(mine), Listing.seller_id != l.seller_id).limit(1)):
        out.append("photo used by another seller")
    prices = sorted(s.scalars(select(Listing.price).where(Listing.category == l.category, Listing.status == "available", Listing.id != l.id)))
    if len(prices) >= 5 and l.price < prices[len(prices) // 2] * Decimal("0.4"):
        out.append("price far below similar items")
    return out

def publish(s, bg, l, u):
    l.status = "available"
    for f in s.scalars(select(Follow).where(Follow.shop_id == u.id)):
        notify(s, bg, f.follower_id, f"{u.username} posted {l.name}")
    hay = f"{l.name} {l.category}".lower()
    for a in s.scalars(select(Alert).where(Alert.user_id != u.id)):
        if all(w in hay for w in a.term.split()):
            notify(s, bg, a.user_id, f"The item you were looking for is posted: {l.name}, by {u.username} in {u.location}")

class Phone(BaseModel):
    phone: str = Field(pattern=r"^\+260\d{9}$")

@router.post("/auth/code")
def send_code(d: Phone, s: Session = Depends(db)):
    old = s.scalar(select(Code).where(Code.phone == d.phone))
    if old and old.expires > datetime.now() + timedelta(minutes=9):
        raise HTTPException(429, "Wait a minute before asking again")
    s.execute(delete(Code).where(Code.phone == d.phone))
    code = f"{secrets.randbelow(1_000_000):06}"
    s.add(Code(phone=d.phone, code=code, expires=datetime.now() + timedelta(minutes=10)))
    s.commit()
    print(f"DEV SMS to {d.phone}: {code}")  # replace with an SMS provider before launch

def check_code(s, phone, code):
    c = s.scalar(select(Code).where(Code.phone == phone).with_for_update())
    if not c or c.expires < datetime.now() or c.tries >= 5:
        raise HTTPException(422, "Request a new code")
    if not secrets.compare_digest(c.code, code):
        c.tries += 1
        s.commit()
        raise HTTPException(422, "Wrong code")
    s.delete(c)

@router.post("/listings/{lid}/submit")
def submit(lid: int, bg: BackgroundTasks, u=Depends(me), s: Session = Depends(db)):
    l = s.get(Listing, lid)
    if not l or l.seller_id != u.id or l.status != "draft":
        raise HTTPException(404, "Draft not found")
    if s.scalar(select(func.count()).select_from(ListingPhoto).where(ListingPhoto.listing_id == lid)) < 3:
        raise HTTPException(422, "Add at least 3 photos")
    if good_sales(s, u.id) >= TRUSTED and not flags(s, l):
        publish(s, bg, l, u)
    else:
        l.status = "pending"
    s.commit()
    return {"status": l.status}

@router.post("/verification")
def verify_me(selfie: UploadFile, nrc: UploadFile, u=Depends(me), s: Session = Depends(db)):
    if u.verified or s.scalar(select(Verification.id).where(Verification.user_id == u.id, Verification.status == "pending")):
        raise HTTPException(409, "Already verified or waiting for review")
    s.add(Verification(user_id=u.id, selfie=image(selfie, "private", encrypt=True)[0], nrc=image(nrc, "private", encrypt=True)[0]))
    s.commit()

class Report(BaseModel):
    kind: str = Field(pattern="^(listing|user)$")
    target: int
    reason: str = Field(min_length=3, max_length=300)

@router.post("/reports")
def report(d: Report, u=Depends(me), s: Session = Depends(db)):
    same = (Flag.kind == d.kind, Flag.target == d.target)
    if not s.get(Listing if d.kind == "listing" else User, d.target):
        raise HTTPException(404, "Not found")
    if s.scalar(select(Flag.id).where(*same, Flag.user_id == u.id)):
        raise HTTPException(409, "You already reported this")
    s.add(Flag(user_id=u.id, **d.model_dump()))
    s.flush()
    if s.scalar(select(func.count()).select_from(Flag).where(*same)) >= 3:
        col = Listing.id if d.kind == "listing" else Listing.seller_id
        for l in s.scalars(select(Listing).where(col == d.target, Listing.status == "available")):
            l.status = "hidden"
    s.commit()

class Rating(BaseModel):
    stars: int = Field(ge=1, le=5)

@router.post("/listings/{lid}/review")
def review(lid: int, d: Rating, u=Depends(me), s: Session = Depends(db)):
    l = s.get(Listing, lid)
    if not l or l.status != "sold" or l.seller_id == u.id:
        raise HTTPException(422, "You can rate only a sold item")
    for a, b in ((u.id, l.seller_id), (l.seller_id, u.id)):
        if not s.scalar(select(Message.id).where(Message.sender_id == a, Message.receiver_id == b).limit(1)):
            raise HTTPException(403, "Chat with the seller first")
    if s.scalar(select(Review.id).where(Review.user_id == u.id, Review.listing_id == lid)):
        raise HTTPException(409, "Already rated")
    s.add(Review(user_id=u.id, seller_id=l.seller_id, listing_id=lid, stars=d.stars))
    s.commit()

mod = APIRouter(prefix="/admin", dependencies=[Depends(admin)])

@mod.get("/queue")
def queue(s: Session = Depends(db)):
    listings = [{"id": l.id, "name": l.name, "price": float(l.price), "status": l.status, "flags": flags(s, l),
                 "reports": list(s.scalars(select(Flag.reason).where(Flag.kind == "listing", Flag.target == l.id))),
                 "photos": list(s.scalars(select(ListingPhoto.path).where(ListingPhoto.listing_id == l.id)))}
                for l in s.scalars(select(Listing).where(Listing.status.in_(["pending", "hidden"])))]
    ids = [{"id": v.id, "username": s.get(User, v.user_id).username}
           for v in s.scalars(select(Verification).where(Verification.status == "pending"))]
    return {"listings": listings, "ids": ids}

@mod.get("/verification/{vid}/{which}")
def id_photo(vid: int, which: str, a=Depends(admin), s: Session = Depends(db)):
    v = s.get(Verification, vid)
    if not v or which not in ("selfie", "nrc"):
        raise HTTPException(404, "Not found")
    s.add(Audit(admin_id=a.id, action=f"viewed verification {vid} {which}"))
    s.commit()
    return read_private_image(getattr(v, which))

@mod.post("/verification/{vid}/{action}")
def decide_id(vid: int, action: str, bg: BackgroundTasks, a=Depends(admin), s: Session = Depends(db)):
    v = s.get(Verification, vid)
    if not v or v.status != "pending" or action not in ("approve", "reject"):
        raise HTTPException(422, "Not allowed")
    v.status = action
    s.get(User, v.user_id).verified = action == "approve"
    notify(s, bg, v.user_id, f"ID check: {action}d" if action == "approve" else "ID check rejected. Please send clearer photos")
    s.add(Audit(admin_id=a.id, action=f"{action} verification {vid}"))
    s.commit()

@mod.post("/listings/{lid}/{action}")
def decide_listing(lid: int, action: str, bg: BackgroundTasks, a=Depends(admin), s: Session = Depends(db)):
    l = s.get(Listing, lid)
    if not l or l.status not in ("pending", "hidden") or action not in ("approve", "reject"):
        raise HTTPException(422, "Not allowed")
    u = s.get(User, l.seller_id)
    if action == "approve":
        if l.status == "pending":
            publish(s, bg, l, u)
        l.status = "available"
        s.execute(delete(Flag).where(((Flag.kind == "listing") & (Flag.target == lid)) | ((Flag.kind == "user") & (Flag.target == u.id))))
    else:
        l.status = "deleted"
        notify(s, bg, u.id, f"{l.name} was not approved")
    s.add(Audit(admin_id=a.id, action=f"{action} listing {lid}"))
    s.commit()
