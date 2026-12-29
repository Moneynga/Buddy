from datetime import datetime
from decimal import Decimal
from sqlalchemy import ForeignKey, Numeric, UniqueConstraint, func
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

class Base(DeclarativeBase):
    pass

class Row:
    id: Mapped[int] = mapped_column(primary_key=True)
    created: Mapped[datetime] = mapped_column(server_default=func.now())

def fk(t): return mapped_column(ForeignKey(t), index=True)

class User(Row, Base):
    __tablename__ = "users"
    username: Mapped[str] = mapped_column(unique=True)
    password: Mapped[str]
    location: Mapped[str]
    is_admin: Mapped[bool] = mapped_column(default=False)
    suspended: Mapped[bool] = mapped_column(default=False)
    phone: Mapped[str | None] = mapped_column(unique=True)
    device: Mapped[str | None]
    verified: Mapped[bool] = mapped_column(default=False)
    picture: Mapped[str | None]
    lat: Mapped[float | None]
    lng: Mapped[float | None]

class StaffAccount(Row, Base):
    __tablename__ = "staff_accounts"
    username: Mapped[str] = mapped_column(unique=True)
    email: Mapped[str | None] = mapped_column(unique=True)
    password: Mapped[str]
    role: Mapped[str] = mapped_column(default="moderator")
    active: Mapped[bool] = mapped_column(default=True)
    two_fa_code: Mapped[str | None]
    two_fa_expires: Mapped[datetime | None]

class Listing(Row, Base):
    __tablename__ = "listings"
    seller_id: Mapped[int] = fk("users.id")
    name: Mapped[str]
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    category: Mapped[str]
    description: Mapped[str] = mapped_column(default="")
    photo: Mapped[str | None]
    status: Mapped[str] = mapped_column(default="available")  # available, sold, deleted

class Follow(Row, Base):
    __tablename__ = "follows"
    follower_id: Mapped[int] = fk("users.id")
    shop_id: Mapped[int] = fk("users.id")

class Block(Row, Base):
    __tablename__ = "user_blocks"
    __table_args__ = (UniqueConstraint("user_id", "blocked_id"),)
    user_id: Mapped[int] = fk("users.id")
    blocked_id: Mapped[int] = fk("users.id")

class Message(Row, Base):
    __tablename__ = "messages"
    sender_id: Mapped[int] = fk("users.id")
    receiver_id: Mapped[int] = fk("users.id")
    text: Mapped[str]

class Notification(Row, Base):
    __tablename__ = "notifications"
    user_id: Mapped[int] = fk("users.id")
    text: Mapped[str]
    read: Mapped[bool] = mapped_column(default=False)

class Alert(Row, Base):
    __tablename__ = "alerts"
    user_id: Mapped[int] = fk("users.id")
    term: Mapped[str]

class Boost(Row, Base):
    __tablename__ = "boosts"
    listing_id: Mapped[int] = fk("listings.id")
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    reference: Mapped[str] = mapped_column(unique=True)
    status: Mapped[str] = mapped_column(default="pending")  # pending, active, refunded
    ends: Mapped[datetime | None]

class Audit(Row, Base):
    __tablename__ = "audit_log"
    admin_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True, nullable=True)
    staff_id: Mapped[int | None] = mapped_column(ForeignKey("staff_accounts.id"), index=True, nullable=True)
    action: Mapped[str]

class BoostEvent(Row, Base):
    __tablename__ = "boost_events"
    boost_id: Mapped[int] = fk("boosts.id")
    admin_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True, nullable=True)
    staff_id: Mapped[int | None] = mapped_column(ForeignKey("staff_accounts.id"), index=True, nullable=True)
    action: Mapped[str]
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    reference: Mapped[str]

class ReportResolution(Row, Base):
    __tablename__ = "report_resolutions"
    report_id: Mapped[int] = mapped_column(ForeignKey("reports.id"), unique=True)
    admin_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True, nullable=True)
    staff_id: Mapped[int | None] = mapped_column(ForeignKey("staff_accounts.id"), index=True, nullable=True)
    category: Mapped[str]

class Code(Row, Base):
    __tablename__ = "codes"
    phone: Mapped[str] = mapped_column(unique=True)
    code: Mapped[str]
    expires: Mapped[datetime]
    tries: Mapped[int] = mapped_column(default=0)

class ListingPhoto(Row, Base):
    __tablename__ = "listing_photos"
    listing_id: Mapped[int] = fk("listings.id")
    path: Mapped[str]
    hash: Mapped[str] = mapped_column(index=True)

class Verification(Row, Base):
    __tablename__ = "verifications"
    user_id: Mapped[int] = fk("users.id")
    selfie: Mapped[str]
    nrc: Mapped[str]
    status: Mapped[str] = mapped_column(default="pending")

class Flag(Row, Base):
    __tablename__ = "reports"
    user_id: Mapped[int] = fk("users.id")
    kind: Mapped[str]
    target: Mapped[int]
    reason: Mapped[str]

class Review(Row, Base):
    __tablename__ = "reviews"
    user_id: Mapped[int] = fk("users.id")
    seller_id: Mapped[int] = fk("users.id")
    listing_id: Mapped[int] = fk("listings.id")
    stars: Mapped[int]
