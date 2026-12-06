"""Usage metering: charge running boxes per interval, sleep boxes at zero balance.

Run every minute (e.g. `python -m schlep.api.metering` from a Fly scheduled machine).
"""
from sqlalchemy import select
from sqlalchemy.orm import Session

from .config import get_settings
from .models import MICROS_PER_CENT, Box, LedgerEntry, balance_micros
from .providers import BoxProvider


def charge_micros(size: str, seconds: int) -> int:
    cents_per_hour = get_settings().price_cents_per_hour[size]
    return cents_per_hour * MICROS_PER_CENT * seconds // 3600


def meter(db: Session, provider: BoxProvider, interval_seconds: int = 60) -> int:
    charged = 0
    for box in db.scalars(select(Box).where(Box.status.in_(["running", "sleeping"]))).all():
        st = provider.get(box.name)
        if st.status != "missing":
            box.status = st.status
        if st.status != "running":
            continue
        db.add(LedgerEntry(user_id=box.user_id, box_id=box.id, amount_micros=-charge_micros(box.size, interval_seconds),
                           reason="usage", seconds=interval_seconds))
        charged += 1
        db.flush()
        if balance_micros(db, box.user_id) <= 0:
            box.status = provider.sleep(box.name).status  # never delete user data for non-payment
    db.commit()
    return charged


if __name__ == "__main__":  # pragma: no cover
    from .db import get_db
    from .providers import get_provider

    db = next(get_db())
    print(f"charged {meter(db, get_provider())} boxes")
