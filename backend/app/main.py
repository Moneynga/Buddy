import uuid
from math import asin, cos, radians, sin, sqrt
from datetime import datetime, timedelta
from decimal import Decimal
from pathlib import Path
from fastapi import BackgroundTasks, Depends, FastAPI, HTTPException, UploadFile, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field
from sqlalchemy import delete, func, or_, select, text, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session
from . import admin_routes, trust, v1_admin, v1_seller
from .core import db, engine, hasher, me, notify, online, push, settings, token, user_id
from .models import *
from .location import AreaUpdate, Spot, update_area, update_coordinates
from .social import has_block_between

Base.metadata.create_all(engine)
with engine.begin() as c:
    for col in ("phone VARCHAR UNIQUE", "device VARCHAR", "verified BOOLEAN NOT NULL DEFAULT false"):
        c.execute(text(f"ALTER TABLE users ADD COLUMN IF NOT EXISTS {col}"))
    for col in ("picture VARCHAR", "lat DOUBLE PRECISION", "lng DOUBLE PRECISION"):
        c.execute(text(f"ALTER TABLE users ADD COLUMN IF NOT EXISTS {col}"))
    c.execute(text("ALTER TABLE notifications ADD COLUMN IF NOT EXISTS read BOOLEAN NOT NULL DEFAULT false"))
    for tbl in ("audit_log", "boost_events", "report_resolutions"):
        c.execute(text(f"ALTER TABLE {tbl} ADD COLUMN IF NOT EXISTS staff_id INTEGER REFERENCES staff_accounts(id)"))
        c.execute(text(f"ALTER TABLE {tbl} ALTER COLUMN admin_id DROP NOT NULL"))
Path("uploads").mkdir(exist_ok=True)
app = FastAPI(title="Buddy API")
origins = [o.strip() for o in settings.cors_origins.split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.mount("/uploads", StaticFiles(directory="uploads"))
app.include_router(admin_routes.router)
app.include_router(trust.router)
app.include_router(trust.mod)
app.include_router(v1_admin.router)
app.include_router(v1_seller.router)

class Register(BaseModel):
    username: str = Field(min_length=3, max_length=20, pattern=r"^[\w.]+$")
    password: str = Field(min_length=8)
    location: str = Field(min_length=2)
    phone: str = Field(pattern=r"^\+260\d{9}$")
    code: str
    device: str = Field(min_length=8)
    lat: float | None = Field(None, ge=-90, le=90)
    lng: float | None = Field(None, ge=-180, le=180)

class Login(BaseModel):
    username: str
    password: str

class ListingIn(BaseModel):
    name: str = Field(min_length=2)
    price: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    category: str
    description: str = ""

class Text(BaseModel):
    text: str = Field(min_length=1, max_length=1000)

class BoostIn(BaseModel):
    listing_id: int
    amount: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    reference: str = Field(min_length=4)

def profile(u): return {"id": u.id, "username": u.username, "location": u.location, "is_admin": u.is_admin, "picture": u.picture}

def item(l, u, boosted=False):
    return {"id": l.id, "name": l.name, "price": float(l.price), "category": l.category,
            "description": l.description, "photo": l.photo, "status": l.status,
            "seller_id": u.id, "seller": u.username, "area": u.location, "picture": u.picture, "verified": u.verified, "boosted": boosted}

def own(s, lid, u):
    l = s.get(Listing, lid)
    if not l or l.seller_id != u.id or l.status == "deleted":
        raise HTTPException(404, "Listing not found")
    return l

@app.post("/auth/register")
def register(d: Register, s: Session = Depends(db)):
    if s.scalar(select(User.id).where(User.device == d.device, User.suspended.is_(True))):
        raise HTTPException(403, "This device can't open new accounts")
    trust.check_code(s, d.phone, d.code)
    u = User(username=d.username.lower(), password=hasher.hash(d.password), location=d.location, phone=d.phone, device=d.device,
             lat=None if d.lat is None else round(d.lat, 3), lng=None if d.lng is None else round(d.lng, 3))
    s.add(u)
    try:
        s.commit()
    except IntegrityError:
        raise HTTPException(409, "That username or phone number is already used")
    return {"token": token(u.id), "user": profile(u)}

@app.post("/auth/login")
def login(d: Login, s: Session = Depends(db)):
    u = s.scalar(select(User).where(User.username == d.username.lower()))
    try:
        hasher.verify(u.password, d.password)
    except Exception:
        raise HTTPException(401, "Wrong username or password")
    if u.suspended:
        raise HTTPException(403, "Account suspended")
    return {"token": token(u.id), "user": profile(u)}

@app.get("/listings")
def search(q: str = "", u=Depends(me), s: Session = Depends(db)):
    term = f"%{q.strip().lower().removesuffix('s')}%"
    boosted = select(Boost.listing_id).where(Boost.status == "active", Boost.ends > func.now())
    flag = Listing.id.in_(boosted)
    rows = s.execute(select(Listing, User, flag).join(User, User.id == Listing.seller_id)
        .where(Listing.status == "available", User.suspended.is_(False),
               or_(Listing.name.ilike(term), Listing.category.ilike(term), User.username.ilike(term)))
        .order_by(flag.desc(), Listing.created.desc()).limit(300))
    def km(o):
        if None in (u.lat, u.lng, o.lat, o.lng):
            return None
        a, b, c, d = map(radians, (u.lat, u.lng, o.lat, o.lng))
        return round(12742 * asin(sqrt(sin((c - a) / 2) ** 2 + cos(a) * cos(c) * sin((d - b) / 2) ** 2)), 1)
    out = [{**item(l, o, boosted), "km": km(o)} for l, o, boosted in rows]
    mine = u.location.split(",")[0].strip().lower()
    # nearest first (GPS, then same area), boosted wins ties
    out.sort(key=lambda i: (i["km"] is None, round(i["km"] or 0), mine not in i["area"].lower(), not i["boosted"]))
    return out[:50]

@app.post("/listings")
def create(d: ListingIn, u=Depends(me), s: Session = Depends(db)):
    if not u.phone:
        raise HTTPException(403, "Selling needs an account with a verified phone number")
    active = s.scalar(select(func.count()).select_from(Listing).where(Listing.seller_id == u.id, Listing.status.not_in(["sold", "deleted", "draft"])))
    if trust.good_sales(s, u.id) < trust.TRUSTED and active >= trust.LIMIT:
        raise HTTPException(403, f"New sellers can have {trust.LIMIT} listings")
    l = Listing(seller_id=u.id, status="draft", **d.model_dump())
    s.add(l)
    s.commit()
    return item(l, u)

@app.patch("/listings/{lid}/status/{status}")
def set_status(lid: int, status: str, u=Depends(me), s: Session = Depends(db)):
    if status not in ("available", "sold", "deleted"):
        raise HTTPException(422, "Unknown status")
    l = own(s, lid, u)
    if status == "available" and l.status != "sold" or status == "sold" and l.status != "available":
        raise HTTPException(422, "This listing needs to be approved first")
    l.status = status
    s.commit()

@app.post("/listings/{lid}/photo")
def photo(lid: int, file: UploadFile, u=Depends(me), s: Session = Depends(db)):
    l = own(s, lid, u)
    if l.status != "draft":
        raise HTTPException(422, "Photos can only be added to a new listing")
    path, digest = trust.image(file, "uploads")
    s.add(ListingPhoto(listing_id=lid, path="/" + path, hash=digest))
    l.photo = l.photo or "/" + path
    s.commit()

@app.get("/shops/{uid}")
def shop(uid: int, u=Depends(me), s: Session = Depends(db)):
    o = s.get(User, uid)
    if not o or o.suspended:
        raise HTTPException(404, "Shop not found")
    rows = s.scalars(select(Listing).where(Listing.seller_id == uid, Listing.status.in_(["available", "sold"] if uid != u.id else ["available", "sold", "pending", "hidden"])))
    return {**profile(o), "picture": o.picture, "verified": o.verified, "sales": trust.good_sales(s, uid),
            "rating": float(s.scalar(select(func.avg(Review.stars)).where(Review.seller_id == uid)) or 0), "listings": [item(l, o) for l in rows],
            "followers": s.scalar(select(func.count()).select_from(Follow).where(Follow.shop_id == uid)),
            "following": bool(s.scalar(select(Follow.id).where(Follow.shop_id == uid, Follow.follower_id == u.id))),
            "blocked": bool(s.scalar(select(Block.id).where(Block.user_id == u.id, Block.blocked_id == uid)))}

@app.post("/blocks/{uid}")
def block_user(uid: int, u=Depends(me), s: Session = Depends(db)):
    if uid == u.id or not s.get(User, uid):
        raise HTTPException(422, "Choose another user")
    if not s.scalar(select(Block.id).where(Block.user_id == u.id, Block.blocked_id == uid)):
        s.add(Block(user_id=u.id, blocked_id=uid))
        s.commit()
    return {"blocked": True}

@app.delete("/blocks/{uid}")
def unblock_user(uid: int, u=Depends(me), s: Session = Depends(db)):
    s.execute(delete(Block).where(Block.user_id == u.id, Block.blocked_id == uid))
    s.commit()
    return {"blocked": False}

@app.get("/blocks")
def blocked_users(u=Depends(me), s: Session = Depends(db)):
    return [{"id": uid, "username": name} for uid, name in s.execute(
        select(User.id, User.username).join(Block, Block.blocked_id == User.id).where(Block.user_id == u.id))]

@app.post("/shops/{uid}/follow")
def follow(uid: int, bg: BackgroundTasks, u=Depends(me), s: Session = Depends(db)):
    if uid == u.id or not s.get(User, uid):
        raise HTTPException(422, "Can't follow this shop")
    where = (Follow.shop_id == uid, Follow.follower_id == u.id)
    if s.scalar(select(Follow.id).where(*where)):
        s.execute(delete(Follow).where(*where))
    else:
        s.add(Follow(follower_id=u.id, shop_id=uid))
        notify(s, bg, uid, f"{u.username} started following you")
    s.commit()

@app.get("/chats")
def inbox(u=Depends(me), s: Session = Depends(db)):
    q = select(Message).where(or_(Message.sender_id == u.id, Message.receiver_id == u.id)).order_by(Message.id.desc())
    last = {}
    for m in s.scalars(q):
        other = m.receiver_id if m.sender_id == u.id else m.sender_id
        last.setdefault(other, m.text)
    return [{"id": i, "username": s.get(User, i).username, "last": t} for i, t in last.items()]

@app.get("/chats/{other}")
def history(other: int, u=Depends(me), s: Session = Depends(db)):
    a = (Message.sender_id == u.id) & (Message.receiver_id == other)
    b = (Message.sender_id == other) & (Message.receiver_id == u.id)
    return [{"text": m.text, "mine": m.sender_id == u.id}
            for m in s.scalars(select(Message).where(or_(a, b)).order_by(Message.id))]

@app.post("/chats/{other}")
def send(other: int, d: Text, bg: BackgroundTasks, u=Depends(me), s: Session = Depends(db)):
    if other == u.id or not s.get(User, other):
        raise HTTPException(404, "User not found")
    if has_block_between(s, u.id, other):
        raise HTTPException(403, "Messaging is unavailable for this conversation")
    s.add(Message(sender_id=u.id, receiver_id=other, text=d.text))
    notify(s, bg, other, f"New message from {u.username}")
    bg.add_task(push, other, {"type": "message", "from": u.id})
    s.commit()

@app.get("/notifications")
def notifications(u=Depends(me), s: Session = Depends(db)):
    q = select(Notification).where(Notification.user_id == u.id).order_by(Notification.id.desc()).limit(50)
    return [{"text": n.text, "read": n.read} for n in s.scalars(q)]

@app.post("/notifications/read")
def mark_read(u=Depends(me), s: Session = Depends(db)):
    s.execute(update(Notification).where(Notification.user_id == u.id).values(read=True))
    s.commit()

@app.get("/me")
def get_me(u=Depends(me)):
    return profile(u)

@app.post("/me/location")
def set_location(d: Spot, u=Depends(me), s: Session = Depends(db)):
    update_coordinates(u, d)
    s.commit()

@app.patch("/me/area")
def set_area(d: AreaUpdate, u=Depends(me), s: Session = Depends(db)):
    update_area(u, d.location)
    s.commit()
    return profile(u)

@app.post("/me/photo")
def set_photo(file: UploadFile, u=Depends(me), s: Session = Depends(db)):
    u.picture = "/" + trust.image(file, "uploads")[0]
    s.commit()

@app.post("/alerts")
def alert(d: Text, u=Depends(me), s: Session = Depends(db)):
    s.add(Alert(user_id=u.id, term=d.text.strip().lower().removesuffix("s")))
    s.commit()

@app.post("/boosts")
def boost(d: BoostIn, u=Depends(me), s: Session = Depends(db)):
    own(s, d.listing_id, u)
    s.add(Boost(**d.model_dump()))
    try:
        s.commit()
    except IntegrityError:
        raise HTTPException(409, "Payment reference already used")

@app.websocket("/ws")
async def socket(ws: WebSocket):
    await ws.accept()
    try:
        uid = user_id(await ws.receive_text())
    except Exception:
        return await ws.close(1008)
    online.setdefault(uid, set()).add(ws)
    try:
        while True:
            await ws.receive_text()
    except WebSocketDisconnect:
        online[uid].discard(ws)
