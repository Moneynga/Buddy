from sqlalchemy import func, select

from .models import Audit, Boost, BoostEvent, Flag, Listing, ReportResolution, Review, StaffAccount, User


def overview(session):
    def count(model, *conditions):
        return session.scalar(select(func.count()).select_from(model).where(*conditions)) or 0

    def boost_total(status):
        return session.scalar(select(func.coalesce(func.sum(Boost.amount), 0)).where(Boost.status == status))

    published = ("available", "sold", "hidden")
    areas = session.execute(
        select(User.location, func.count(Listing.id))
        .join(Listing, Listing.seller_id == User.id)
        .where(Listing.status.in_(published))
        .group_by(User.location).order_by(func.count(Listing.id).desc(), User.location)
    )
    ratings = dict(session.execute(select(Review.stars, func.count()).group_by(Review.stars)).all())
    return {
        "signups": count(User),
        "active_sellers": session.scalar(select(func.count(func.distinct(Listing.seller_id)))
                                         .where(Listing.status == "available")) or 0,
        "listings_by_area": [{"area": area, "count": n} for area, n in areas],
        "sold_listings": count(Listing, Listing.status == "sold"),
        "ratings": {str(stars): ratings.get(stars, 0) for stars in range(1, 6)},
        "boost_income_net": str(boost_total("active")),
        "boost_refunds": str(boost_total("refunded")),
        "reports": count(Flag),
        "unresolved_reports": count(Flag, ~Flag.id.in_(select(ReportResolution.report_id))),
        "classified_fraud_reports": count(ReportResolution, ReportResolution.category == "fraud"),
    }


def report_rows(session):
    rows = session.execute(select(Flag, User.username, ReportResolution)
                           .join(User, User.id == Flag.user_id)
                           .outerjoin(ReportResolution, ReportResolution.report_id == Flag.id)
                           .order_by(Flag.id.desc()))
    return [{"id": f.id, "kind": f.kind, "target": f.target, "reporter": name,
             "reason": f.reason, "status": "resolved" if resolution else "open",
             "category": resolution.category if resolution else None, "created_at": f.created.isoformat()}
            for f, name, resolution in rows]


def audit_rows(session):
    rows = session.execute(
        select(Audit, User.username, StaffAccount.username)
        .outerjoin(User, User.id == Audit.admin_id)
        .outerjoin(StaffAccount, StaffAccount.id == Audit.staff_id)
        .order_by(Audit.id.desc())
    )
    return [{"id": a.id, "admin": staff_name or user_name or "staff", "action": a.action, "category": "Admin",
             "created_at": a.created.isoformat()} for a, user_name, staff_name in rows]


def boost_events(session, boost_id):
    events = session.scalars(select(BoostEvent).where(BoostEvent.boost_id == boost_id)
                             .order_by(BoostEvent.id))
    return [{"action": e.action, "amount": str(e.amount), "reference": e.reference,
             "admin_id": e.admin_id, "created_at": e.created.isoformat()} for e in events]
