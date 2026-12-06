"""Create tables. PoC only; switch to Alembic before the beta."""
from . import models  # noqa: F401  (register tables)
from .db import Base, init_engine

if __name__ == "__main__":
    Base.metadata.create_all(init_engine())
    print("tables created")
