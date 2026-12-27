from datetime import datetime, timedelta, timezone
import jwt
from argon2 import PasswordHasher
from fastapi import Depends, HTTPException, WebSocket
from fastapi.security import HTTPBearer
from pydantic_settings import BaseSettings
from sqlalchemy import create_engine
from sqlalchemy.orm import Session
from .models import Notification, User

class Settings(BaseSettings):
    database_url: str
    jwt_secret: str
    model_config = {"env_file": ".env"}

settings = Settings()
engine = create_engine(settings.database_url, pool_pre_ping=True)
hasher = PasswordHasher()

def db():
    with Session(engine) as s:
        yield s

def token(uid: int):
    exp = datetime.now(timezone.utc) + timedelta(days=7)
    return jwt.encode({"sub": str(uid), "exp": exp}, settings.jwt_secret, "HS256")

def user_id(t: str) -> int:
    try:
        return int(jwt.decode(t, settings.jwt_secret, ["HS256"])["sub"])
    except jwt.PyJWTError:
        raise HTTPException(401, "Please log in again")

def me(c=Depends(HTTPBearer()), s: Session = Depends(db)) -> User:
    u = s.get(User, user_id(c.credentials))
    if not u or u.suspended:
        raise HTTPException(403, "Account unavailable")
    return u

def admin(u: User = Depends(me)) -> User:
    if not u.is_admin:
        raise HTTPException(403, "Admins only")
    return u

online: dict[int, set[WebSocket]] = {}

async def push(uid: int, data: dict):
    for ws in list(online.get(uid, ())):
        try:
            await ws.send_json(data)
        except Exception:
            online[uid].discard(ws)

def notify(s, bg, uid, text):
    s.add(Notification(user_id=uid, text=text))
    bg.add_task(push, uid, {"type": "notification", "text": text})
