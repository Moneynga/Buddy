import hmac
import secrets
from datetime import datetime, timedelta, timezone
import jwt
from argon2 import PasswordHasher
from fastapi import Depends, HTTPException, Request, Response, WebSocket
from fastapi.security import HTTPBearer
from pydantic_settings import BaseSettings
from sqlalchemy import create_engine
from sqlalchemy.orm import Session
from .models import Notification, StaffAccount, User

AUDIENCE_MOBILE = "mobile"
AUDIENCE_SELLER_WEB = "seller-web"
AUDIENCE_ADMIN = "admin"


class Settings(BaseSettings):
    database_url: str
    jwt_secret: str
    cors_origins: str = "http://localhost:5173,http://localhost:5174,http://127.0.0.1:5173,http://127.0.0.1:5174"
    cookie_secure: bool = False
    model_config = {"env_file": ".env"}


settings = Settings()
engine = create_engine(settings.database_url, pool_pre_ping=True)
hasher = PasswordHasher()


def db():
    with Session(engine) as s:
        yield s


def token(uid: int, audience: str = AUDIENCE_MOBILE, minutes: int | None = None) -> str:
    delta = timedelta(minutes=minutes) if minutes is not None else timedelta(days=7)
    exp = datetime.now(timezone.utc) + delta
    return jwt.encode({"sub": str(uid), "aud": audience, "exp": exp}, settings.jwt_secret, "HS256")


def decode_token(t: str, audience: str = AUDIENCE_MOBILE) -> int:
    try:
        payload = jwt.decode(t, settings.jwt_secret, algorithms=["HS256"], audience=audience)
        return int(payload["sub"])
    except jwt.PyJWTError:
        raise HTTPException(401, "Please log in again")


def user_id(t: str) -> int:
    return decode_token(t, AUDIENCE_MOBILE)


def me(c=Depends(HTTPBearer()), s: Session = Depends(db)) -> User:
    u = s.get(User, decode_token(c.credentials, AUDIENCE_MOBILE))
    if not u or u.suspended:
        raise HTTPException(403, "Account unavailable")
    return u


def admin(u: User = Depends(me)) -> User:
    if not u.is_admin:
        raise HTTPException(403, "Admins only")
    return u


def _extract_web_session(request: Request, cookie_prefix: str, audience: str) -> int:
    session_cookie = request.cookies.get(f"{cookie_prefix}_session")
    if session_cookie:
        if request.method in ("POST", "PUT", "PATCH", "DELETE"):
            csrf_cookie = request.cookies.get(f"{cookie_prefix}_csrf") or ""
            csrf_header = request.headers.get("X-CSRF-Token") or ""
            if not csrf_cookie or not hmac.compare_digest(csrf_cookie, csrf_header):
                raise HTTPException(403, "Invalid CSRF token")
        return decode_token(session_cookie, audience)
    auth = request.headers.get("Authorization", "")
    if auth.startswith("Bearer "):
        return decode_token(auth[7:].strip(), audience)
    raise HTTPException(401, "Authentication required")


def seller_web_user(request: Request, s: Session = Depends(db)) -> User:
    uid = _extract_web_session(request, "buddy_seller", AUDIENCE_SELLER_WEB)
    u = s.get(User, uid)
    if not u or u.suspended:
        raise HTTPException(403, "Account unavailable")
    return u


def staff_admin(request: Request, s: Session = Depends(db)) -> StaffAccount:
    sid = _extract_web_session(request, "buddy_admin", AUDIENCE_ADMIN)
    staff = s.get(StaffAccount, sid)
    if not staff or not staff.active:
        raise HTTPException(403, "Staff account unavailable")
    return staff


def set_session_cookies(response: Response, prefix: str, jwt_token: str, max_age: int) -> str:
    csrf = secrets.token_urlsafe(24)
    response.set_cookie(
        key=f"{prefix}_session",
        value=jwt_token,
        httponly=True,
        secure=settings.cookie_secure,
        samesite="lax",
        max_age=max_age,
        path="/",
    )
    response.set_cookie(
        key=f"{prefix}_csrf",
        value=csrf,
        httponly=False,
        secure=settings.cookie_secure,
        samesite="lax",
        max_age=max_age,
        path="/",
    )
    return csrf


def clear_session_cookies(response: Response, prefix: str) -> None:
    response.delete_cookie(f"{prefix}_session", path="/")
    response.delete_cookie(f"{prefix}_csrf", path="/")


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
