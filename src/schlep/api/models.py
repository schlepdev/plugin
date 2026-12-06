import secrets
from datetime import datetime, timezone

from sqlalchemy import ForeignKey, String, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .db import Base


def _now() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    github_login: Mapped[str] = mapped_column(String(100), unique=True)
    created_at: Mapped[datetime] = mapped_column(default=_now)
    boxes: Mapped[list["Box"]] = relationship(back_populates="user")


class ApiToken(Base):
    __tablename__ = "api_tokens"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    created_at: Mapped[datetime] = mapped_column(default=_now)

    @staticmethod
    def new_secret() -> str:
        return "sch_" + secrets.token_urlsafe(32)


class Box(Base):
    __tablename__ = "boxes"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    name: Mapped[str] = mapped_column(String(63), unique=True)  # provider-side name
    label: Mapped[str] = mapped_column(String(63))  # user-facing name
    size: Mapped[str] = mapped_column(String(16), default="standard")
    repo_url: Mapped[str | None] = mapped_column(String(500))
    branch: Mapped[str | None] = mapped_column(String(200))
    status: Mapped[str] = mapped_column(String(16), default="creating")  # creating|running|sleeping|deleted
    url: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(default=_now)
    user: Mapped[User] = relationship(back_populates="boxes")


class LedgerEntry(Base):
    """Credit ledger in micro-dollars (1e-6 USD) so per-minute charges stay exact. Positive = credit."""

    __tablename__ = "credit_ledger"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    box_id: Mapped[int | None] = mapped_column(ForeignKey("boxes.id"))
    amount_micros: Mapped[int]
    reason: Mapped[str] = mapped_column(String(32))  # trial|topup|usage
    seconds: Mapped[int | None]
    created_at: Mapped[datetime] = mapped_column(default=_now)


MICROS_PER_CENT = 10_000


def balance_micros(db, user_id: int) -> int:
    from sqlalchemy import select

    return db.scalar(select(func.coalesce(func.sum(LedgerEntry.amount_micros), 0)).where(LedgerEntry.user_id == user_id))


def balance_cents(db, user_id: int) -> int:
    return balance_micros(db, user_id) // MICROS_PER_CENT
