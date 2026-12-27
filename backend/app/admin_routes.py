from datetime import datetime, timedelta
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session
from .core import admin, db
from .models import Audit, Boost, User

router = APIRouter(prefix="/admin", dependencies=[Depends(admin)])

@router.get("/users")
def users(s: Session = Depends(db)):
    return [{"id": u.id, "username": u.username, "location": u.location, "suspended": u.suspended}
            for u in s.scalars(select(User).order_by(User.id.desc()))]

@router.post("/users/{uid}/suspend")
def suspend(uid: int, a=Depends(admin), s: Session = Depends(db)):
    u = s.get(User, uid)
    if not u or u.is_admin:
        raise HTTPException(422, "Can't suspend this account")
    u.suspended = not u.suspended
    s.add(Audit(admin_id=a.id, action=f"user {uid} suspended={u.suspended}"))
    s.commit()

@router.get("/boosts")
def boosts(s: Session = Depends(db)):
    return [{"id": b.id, "amount": float(b.amount), "reference": b.reference, "status": b.status}
            for b in s.scalars(select(Boost).order_by(Boost.id.desc()))]

@router.post("/boosts/{bid}/{action}")
def decide(bid: int, action: str, note: str = "", a=Depends(admin), s: Session = Depends(db)):
    b = s.get(Boost, bid, with_for_update=True)
    if not b:
        raise HTTPException(404, "Payment not found")
    if action == "approve" and b.status == "pending":
        b.status, b.ends = "active", datetime.now() + timedelta(days=7)
    elif action == "refund" and b.status != "refunded" and note.strip():
        b.status = "refunded"  # send the money by MoMo/Airtel first; this records it
    else:
        raise HTTPException(422, "Not allowed. Refunds need a transaction reference")
    s.add(Audit(admin_id=a.id, action=f"{action} boost {bid} {note}".strip()))
    s.commit()
