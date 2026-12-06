import hashlib
import os
import re
import secrets
from datetime import datetime, timezone

from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from .bootstrap import bootstrap_commands
from .config import get_settings
from .db import get_db
from .models import MICROS_PER_CENT, ApiToken, Box, LedgerEntry, User, balance_cents, balance_micros
from .providers import BoxProvider, get_provider

app = FastAPI(title="Schlep API", version="0.0.1")

LABEL_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,40}$")


def _hash(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def current_user(authorization: str = Header(default=""), db: Session = Depends(get_db)) -> User:
    token = authorization.removeprefix("Bearer ").strip()
    row = db.scalar(select(ApiToken).where(ApiToken.token_hash == _hash(token))) if token else None
    if not row:
        raise HTTPException(401, "invalid or missing Schlep token")
    return db.get(User, row.user_id)


# --- schemas ---------------------------------------------------------------
class BoxIn(BaseModel):
    label: str = Field(default="main")
    size: str = "standard"
    repo_url: str | None = None
    branch: str | None = None
    setup: list[str] = []


class BoxOut(BaseModel):
    label: str
    size: str
    status: str
    repo_url: str | None
    url: str | None


def _out(b: Box) -> BoxOut:
    return BoxOut(label=b.label, size=b.size, status=b.status, repo_url=b.repo_url, url=b.url)


# --- routes ----------------------------------------------------------------
@app.get("/healthz")
def healthz():
    return {"ok": True}


class DevUserIn(BaseModel):
    github_login: str


@app.post("/v1/dev/users")
def dev_create_user(body: DevUserIn, db: Session = Depends(get_db)):
    """Dev-only sign-up until GitHub OAuth lands. Disabled unless SCHLEP_DEV=1."""
    if os.environ.get("SCHLEP_DEV") != "1":
        raise HTTPException(404)
    user = db.scalar(select(User).where(User.github_login == body.github_login))
    if not user:
        user = User(github_login=body.github_login)
        db.add(user)
        db.flush()
        db.add(LedgerEntry(user_id=user.id, amount_micros=get_settings().trial_credit_cents * MICROS_PER_CENT, reason="trial"))
    secret = ApiToken.new_secret()
    db.add(ApiToken(user_id=user.id, token_hash=_hash(secret)))
    db.commit()
    return {"token": secret}


@app.get("/v1/me")
def me(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return {"github_login": user.github_login, "balance_cents": balance_cents(db, user.id)}


def _get_box(db: Session, user: User, label: str) -> Box:
    box = db.scalar(select(Box).where(Box.user_id == user.id, Box.label == label, Box.status != "deleted"))
    if not box:
        raise HTTPException(404, f"no box named {label}")
    return box


@app.post("/v1/boxes", response_model=BoxOut)
def up(body: BoxIn, user: User = Depends(current_user), db: Session = Depends(get_db),
       provider: BoxProvider = Depends(get_provider)):
    if not LABEL_RE.match(body.label):
        raise HTTPException(422, "label must be lowercase letters, digits and dashes")
    if body.size not in get_settings().price_cents_per_hour:
        raise HTTPException(422, f"unknown size {body.size}")
    if balance_micros(db, user.id) <= 0:
        raise HTTPException(402, "out of credit")

    box = db.scalar(select(Box).where(Box.user_id == user.id, Box.label == body.label, Box.status != "deleted"))
    if box:  # wake an existing box
        provider.exec(box.name, "true")
        box.status = "running"
        db.commit()
        return _out(box)

    name = f"s-{user.id}-{body.label}-{secrets.token_hex(3)}"
    st = provider.create(name, body.size)
    box = Box(user_id=user.id, name=name, label=body.label, size=body.size, repo_url=body.repo_url,
              branch=body.branch, status="running", url=st.url)
    db.add(box)
    db.commit()
    for cmd in bootstrap_commands(body.repo_url, body.branch, body.setup):
        res = provider.exec(name, cmd)
        if res.exit_code != 0:
            raise HTTPException(500, f"bootstrap failed at: {cmd}\n{res.stderr[-2000:]}")
    return _out(box)


@app.get("/v1/boxes", response_model=list[BoxOut])
def ls(user: User = Depends(current_user), db: Session = Depends(get_db),
       provider: BoxProvider = Depends(get_provider)):
    boxes = db.scalars(select(Box).where(Box.user_id == user.id, Box.status != "deleted")).all()
    for b in boxes:
        st = provider.get(b.name)
        if st.status != "missing":
            b.status = st.status
    db.commit()
    return [_out(b) for b in boxes]


@app.post("/v1/boxes/{label}/sleep", response_model=BoxOut)
def sleep(label: str, user: User = Depends(current_user), db: Session = Depends(get_db),
          provider: BoxProvider = Depends(get_provider)):
    box = _get_box(db, user, label)
    box.status = provider.sleep(box.name).status
    db.commit()
    return _out(box)


@app.post("/v1/boxes/{label}/checkpoint")
def checkpoint(label: str, comment: str | None = None, user: User = Depends(current_user),
               db: Session = Depends(get_db), provider: BoxProvider = Depends(get_provider)):
    box = _get_box(db, user, label)
    return {"checkpoint": provider.checkpoint(box.name, comment)}


@app.delete("/v1/boxes/{label}")
def down(label: str, user: User = Depends(current_user), db: Session = Depends(get_db),
         provider: BoxProvider = Depends(get_provider)):
    box = _get_box(db, user, label)
    provider.delete(box.name)
    box.status = "deleted"
    db.commit()
    return {"deleted": label}
