from sqlalchemy.orm import Session


def test_requires_token(client):
    assert client.get("/v1/boxes").status_code == 401


def test_trial_credit(client, auth):
    assert client.get("/v1/me", headers=auth).json() == {"github_login": "blake", "balance_cents": 500}


def test_up_bootstraps_unmodified_claude_and_clones(client, auth, provider):
    r = client.post("/v1/boxes", headers=auth, json={
        "label": "main", "repo_url": "https://github.com/x/y.git", "branch": "dev", "setup": ["uv sync"]})
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "running"
    (name,) = provider.boxes
    cmds = provider.commands[name]
    assert cmds[0] == "curl -fsSL https://claude.ai/install.sh | bash"
    assert "git clone --branch dev https://github.com/x/y.git ~/work" in cmds[1]
    assert cmds[2] == "cd ~/work && uv sync"
    # Credentials are never touched by the control plane.
    assert not any(".claude" in c or "login" in c for c in cmds)


def test_up_twice_wakes_same_box(client, auth, provider):
    client.post("/v1/boxes", headers=auth, json={"label": "main"})
    client.post("/v1/boxes/main/sleep", headers=auth)
    r = client.post("/v1/boxes", headers=auth, json={"label": "main"})
    assert r.json()["status"] == "running"
    assert len(provider.boxes) == 1


def test_ls_sleep_checkpoint_down(client, auth, provider):
    client.post("/v1/boxes", headers=auth, json={"label": "api", "size": "large"})
    assert [b["label"] for b in client.get("/v1/boxes", headers=auth).json()] == ["api"]
    assert client.post("/v1/boxes/api/sleep", headers=auth).json()["status"] == "sleeping"
    assert client.post("/v1/boxes/api/checkpoint", headers=auth).json()["checkpoint"] == "cp-1"
    assert client.delete("/v1/boxes/api", headers=auth).status_code == 200
    assert client.get("/v1/boxes", headers=auth).json() == []
    assert provider.boxes == {}


def test_bad_label_and_size(client, auth):
    assert client.post("/v1/boxes", headers=auth, json={"label": "Bad Label"}).status_code == 422
    assert client.post("/v1/boxes", headers=auth, json={"size": "huge"}).status_code == 422


def test_metering_charges_and_sleeps_at_zero(client, auth, provider, db_engine):
    from schlep.api.metering import charge_micros, meter
    from schlep.api.models import User, balance_cents, balance_micros

    client.post("/v1/boxes", headers=auth, json={"label": "main"})
    assert charge_micros("standard", 3600) == 300_000  # $0.30 an hour
    with Session(db_engine) as db:
        assert meter(db, provider, 60) == 1
        uid = db.query(User).one().id
        assert balance_micros(db, uid) == 5_000_000 - 5_000  # half a cent a minute
        meter(db, provider, 3600 * 17)  # $5.10 more: overdrawn
        assert balance_cents(db, uid) < 0
    (st,) = provider.boxes.values()
    assert st.status == "sleeping"  # slept, not deleted
    assert client.post("/v1/boxes", headers=auth, json={"label": "other"}).status_code == 402
