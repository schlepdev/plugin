import os

import pytest
from fastapi.testclient import TestClient

os.environ.setdefault("SCHLEP_DEV", "1")
TEST_DB = os.environ.get("SCHLEP_TEST_DATABASE_URL", "sqlite://")


@pytest.fixture
def provider():
    from schlep.api.providers import FakeProvider

    return FakeProvider()


@pytest.fixture
def db_engine():
    from schlep.api import models  # noqa: F401
    from schlep.api.db import Base, init_engine

    eng = init_engine(TEST_DB)
    Base.metadata.drop_all(eng)
    Base.metadata.create_all(eng)
    yield eng
    Base.metadata.drop_all(eng)


@pytest.fixture
def client(db_engine, provider):
    from schlep.api.main import app
    from schlep.api.providers import get_provider

    app.dependency_overrides[get_provider] = lambda: provider
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


@pytest.fixture
def auth(client):
    tok = client.post("/v1/dev/users", json={"github_login": "blake"}).json()["token"]
    return {"Authorization": f"Bearer {tok}"}
