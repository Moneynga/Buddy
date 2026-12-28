from datetime import datetime, timedelta
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session
from .core import admin, db
from .models import Audit, Boost, BoostEvent, Flag, ReportResolution, User
from . import reporting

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
    return [{"id": b.id, "amount": float(b.amount), "reference": b.reference, "status": b.status,
             "ends": b.ends.isoformat() if b.ends else None, "events": reporting.boost_events(s, b.id)}
            for b in s.scalars(select(Boost).order_by(Boost.id.desc()))]

@router.post("/boosts/{bid}/{action}")
def decide(bid: int, action: str, note: str = "", a=Depends(admin), s: Session = Depends(db)):
    b = s.get(Boost, bid, with_for_update=True)
    if not b:
        raise HTTPException(404, "Payment not found")
    if action == "approve" and b.status == "pending":
        b.status, b.ends = "active", datetime.now() + timedelta(days=7)
    elif action == "refund" and b.status != "refunded" and note.strip() and len(note.strip()) <= 200:
        b.status = "refunded"  # send the money by MoMo/Airtel first; this records it
    else:
        raise HTTPException(422, "Not allowed. Refunds need a transaction reference")
    s.add(BoostEvent(boost_id=b.id, admin_id=a.id, action=action, amount=b.amount,
                     reference=b.reference if action == "approve" else note.strip()))
    s.add(Audit(admin_id=a.id, action=f"{action} boost {bid} {note.strip()}".strip()))
    s.commit()

@router.get("/overview")
def overview(s: Session = Depends(db)):
    return reporting.overview(s)

@router.get("/reports")
def reports(s: Session = Depends(db)):
    return reporting.report_rows(s)

@router.get("/audit")
def audit(s: Session = Depends(db)):
    return reporting.audit_rows(s)

@router.post("/reports/{rid}/resolve")
def resolve_report(rid: int, category: Literal["fraud", "other"], a=Depends(admin), s: Session = Depends(db)):
    if not s.get(Flag, rid, with_for_update=True):
        raise HTTPException(404, "Report not found")
    if s.scalar(select(ReportResolution.id).where(ReportResolution.report_id == rid)):
        raise HTTPException(409, "Report already resolved")
    s.add(ReportResolution(report_id=rid, admin_id=a.id, category=category))
    s.add(Audit(admin_id=a.id, action=f"resolved report {rid} ({category})"))
    s.commit()
