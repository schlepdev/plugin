"""Fly Sprites backend.

Endpoint shapes follow https://api.sprites.dev/openapi.json as read on 2026-12-06.
TODO(week 1): verify exec response format and checkpoint paths against a live
token, or swap the HTTP calls for the official `sprites-py` SDK.
"""
import httpx

from .base import BoxState, ExecResult

_STATUS = {"running": "running", "warm": "sleeping", "cold": "sleeping", "suspended": "sleeping"}


class SpritesProvider:
    def __init__(self, token: str, base_url: str = "https://api.sprites.dev") -> None:
        self.http = httpx.Client(base_url=base_url, headers={"Authorization": f"Bearer {token}"}, timeout=60)

    def _state(self, data: dict) -> BoxState:
        data = data.get("data", data)
        return BoxState(name=data["name"], status=_STATUS.get(data.get("status", ""), "running"), url=data.get("url"))

    def create(self, name: str, size: str) -> BoxState:
        # Sprites size is managed per org/plan today; `size` is kept for metering.
        r = self.http.put(f"/v1/sprites/{name}", json={"name": name, "wait_for_capacity": True})
        r.raise_for_status()
        return self._state(r.json())

    def get(self, name: str) -> BoxState:
        r = self.http.get(f"/v1/sprites/{name}")
        if r.status_code == 404:
            return BoxState(name=name, status="missing")
        r.raise_for_status()
        return self._state(r.json())

    def exec(self, name: str, command: str) -> ExecResult:
        r = self.http.post(f"/v1/sprites/{name}/exec", json={"command": command}, timeout=600)
        r.raise_for_status()
        body = r.json() if r.headers.get("content-type", "").startswith("application/json") else {"stdout": r.text}
        return ExecResult(exit_code=body.get("exit_code", 0), stdout=body.get("stdout", ""), stderr=body.get("stderr", ""))

    def sleep(self, name: str) -> BoxState:
        # Sprites sleep on their own when idle; nothing to force. Report current state.
        return self.get(name)

    def checkpoint(self, name: str, comment: str | None = None) -> str:
        r = self.http.post(f"/v1/sprites/{name}/checkpoints", json={"comment": comment} if comment else {})
        r.raise_for_status()
        return r.json().get("id", "")

    def delete(self, name: str) -> None:
        r = self.http.delete(f"/v1/sprites/{name}")
        if r.status_code not in (200, 202, 204, 404):
            r.raise_for_status()
