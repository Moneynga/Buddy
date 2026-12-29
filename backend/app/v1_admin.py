import secrets
from datetime import datetime, timedelta
from typing import Literal
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Response
from pydantic import BaseModel, Field
from sqlalchemy import delete, select
from sqlalchemy.orm import Session
from . import reporting, trust
from .core import (
    AUDIENCE_ADMIN,
    clear_session_cookies,
    db,
    hasher,
    notify,
    set_session_cookies,
    staff_admin,
    token,
)
from .models import Audit, Boost, BoostEvent, Flag, Listing, ListingPhoto, ReportResolution, StaffAccount, User, Verification

router = APIRouter(prefix="/api/v1/admin")


class StaffLoginIn(BaseModel):
    username: str
    password: str


class StaffVerifyIn(BaseModel):
    username: str
    code: str = Field(min_length=6, max_length=6)


def _staff_profile(st: StaffAccount) -> dict:
    return {"id": st.id, "username": st.username, "email": st.email, "role": st.role}


@router.post("/auth/login")
def staff_login(d: StaffLoginIn, s: Session = Depends(db)):
    st = s.scalar(select(StaffAccount).where(StaffAccount.username == d.username.strip().lower()))
    try:
        if not st or not st.active:
            raise ValueError("inactive")
        hasher.verify(st.password, d.password)
    except Exception:
        raise HTTPException(401, "Invalid staff credentials")
    code = f"{secrets.randbelow(1_000_000):06}"
    st.two_fa_code = code
    st.two_fa_expires = datetime.now() + timedelta(minutes=10)
    s.commit()
    print(f"DEV STAFF 2FA for {st.username}: {code}")
    return {"challenge_required": True, "username": st.username}


@router.post("/auth/verify")
def staff_verify(d: StaffVerifyIn, response: Response, s: Session = Depends(db)):
    st = s.scalar(select(StaffAccount).where(StaffAccount.username == d.username.strip().lower()))
    if not st or not st.active or not st.two_fa_code or not st.two_fa_expires:
        raise HTTPException(401, "Invalid or expired verification challenge")
    if st.two_fa_expires < datetime.now() or not secrets.compare_digest(st.two_fa_code, d.code.strip()):
        raise HTTPException(401, "Invalid or expired 2FA code")
    st.two_fa_code = None
    st.two_fa_expires = None
    s.add(Audit(staff_id=st.id, action="staff login verified"))
    s.commit()
    jwt_tok = token(st.id, audience=AUDIENCE_ADMIN, minutes=120)
    csrf = set_session_cookies(response, "buddy_admin", jwt_tok, max_age=7200)
    return {"staff": _staff_profile(st), "csrf_token": csrf}


@router.post("/auth/logout")
def staff_logout(response: Response):
    clear_session_cookies(response, "buddy_admin")
    return {"ok": True}


@router.get("/auth/me")
def staff_me(st: StaffAccount = Depends(staff_admin)):
    return _staff_profile(st)


@router.get("/overview")
def overview(st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    return reporting.overview(s)


@router.get("/users")
def users(st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    return [
        {
            "id": u.id,
            "username": u.username,
            "phone": u.phone,
            "location": u.location,
            "verified": u.verified,
            "suspended": u.suspended,
        }
        for u in s.scalars(select(User).order_by(User.id.desc()))
    ]


@router.post("/users/{uid}/suspend")
def suspend(uid: int, st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    u = s.get(User, uid)
    if not u:
        raise HTTPException(404, "Account not found")
    u.suspended = not u.suspended
    s.add(Audit(staff_id=st.id, action=f"user {uid} suspended={u.suspended}"))
    s.commit()
    return {"id": u.id, "suspended": u.suspended}


@router.get("/boosts")
def boosts(st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    return [
        {
            "id": b.id,
            "listing_id": b.listing_id,
            "amount": float(b.amount),
            "reference": b.reference,
            "status": b.status,
            "ends": b.ends.isoformat() if b.ends else None,
            "events": reporting.boost_events(s, b.id),
        }
        for b in s.scalars(select(Boost).order_by(Boost.id.desc()))
    ]


@router.post("/boosts/{bid}/{action}")
def decide_boost(bid: int, action: str, note: str = "", st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    b = s.get(Boost, bid, with_for_update=True)
    if not b:
        raise HTTPException(404, "Payment not found")
    if action == "approve" and b.status == "pending":
        b.status, b.ends = "active", datetime.now() + timedelta(days=7)
    elif action == "refund" and b.status != "refunded" and note.strip() and len(note.strip()) <= 200:
        b.status = "refunded"
    else:
        raise HTTPException(422, "Not allowed. Refunds need a transaction reference")
    s.add(
        BoostEvent(
            boost_id=b.id,
            staff_id=st.id,
            action=action,
            amount=b.amount,
            reference=b.reference if action == "approve" else note.strip(),
        )
    )
    s.add(Audit(staff_id=st.id, action=f"{action} boost {bid} {note.strip()}".strip()))
    s.commit()
    return {"id": b.id, "status": b.status}


@router.get("/queue")
def queue(st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    listings = [
        {
            "id": l.id,
            "name": l.name,
            "price": float(l.price),
            "status": l.status,
            "flags": trust.flags(s, l),
            "reports": list(s.scalars(select(Flag.reason).where(Flag.kind == "listing", Flag.target == l.id))),
            "photos": list(s.scalars(select(ListingPhoto.path).where(ListingPhoto.listing_id == l.id))),
        }
        for l in s.scalars(select(Listing).where(Listing.status.in_(["pending", "hidden"])))
    ]
    ids = [
        {"id": v.id, "username": s.get(User, v.user_id).username}
        for v in s.scalars(select(Verification).where(Verification.status == "pending"))
    ]
    return {"listings": listings, "ids": ids}


@router.get("/verification/{vid}/{which}")
def id_photo(vid: int, which: str, st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    v = s.get(Verification, vid)
    if not v or which not in ("selfie", "nrc"):
        raise HTTPException(404, "Not found")
    s.add(Audit(staff_id=st.id, action=f"viewed verification {vid} {which}"))
    s.commit()
    return trust.read_private_image(getattr(v, which))


@router.post("/verification/{vid}/{action}")
def decide_id(vid: int, action: str, bg: BackgroundTasks, st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    v = s.get(Verification, vid)
    if not v or v.status != "pending" or action not in ("approve", "reject"):
        raise HTTPException(422, "Not allowed")
    v.status = action
    s.get(User, v.user_id).verified = action == "approve"
    notify(s, bg, v.user_id, f"ID check: {action}d" if action == "approve" else "ID check rejected. Please send clearer photos")
    s.add(Audit(staff_id=st.id, action=f"{action} verification {vid}"))
    s.commit()
    return {"id": v.id, "status": v.status}


@router.post("/listings/{lid}/{action}")
def decide_listing(lid: int, action: str, bg: BackgroundTasks, st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    l = s.get(Listing, lid)
    if not l or l.status not in ("pending", "hidden") or action not in ("approve", "reject"):
        raise HTTPException(422, "Not allowed")
    u = s.get(User, l.seller_id)
    if action == "approve":
        if l.status == "pending":
            trust.publish(s, bg, l, u)
        l.status = "available"
        s.execute(delete(Flag).where(((Flag.kind == "listing") & (Flag.target == lid)) | ((Flag.kind == "user") & (Flag.target == u.id))))
    else:
        l.status = "deleted"
        notify(s, bg, u.id, f"{l.name} was not approved")
    s.add(Audit(staff_id=st.id, action=f"{action} listing {lid}"))
    s.commit()
    return {"id": l.id, "status": l.status}


@router.get("/reports")
def reports(st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    return reporting.report_rows(s)


@router.post("/reports/{rid}/resolve")
def resolve_report(rid: int, category: Literal["fraud", "other"], st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    if not s.get(Flag, rid, with_for_update=True):
        raise HTTPException(404, "Report not found")
    if s.scalar(select(ReportResolution.id).where(ReportResolution.report_id == rid)):
        raise HTTPException(409, "Report already resolved")
    s.add(ReportResolution(report_id=rid, staff_id=st.id, category=category))
    s.add(Audit(staff_id=st.id, action=f"resolved report {rid} ({category})"))
    s.commit()
    return {"id": rid, "status": "resolved", "category": category}


@router.get("/audit")
def audit(st: StaffAccount = Depends(staff_admin), s: Session = Depends(db)):
    return reporting.audit_rows(s)
