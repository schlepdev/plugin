from dataclasses import dataclass
from typing import Protocol


@dataclass
class BoxState:
    name: str
    status: str  # running | sleeping | missing
    url: str | None = None


@dataclass
class ExecResult:
    exit_code: int
    stdout: str
    stderr: str = ""


class BoxProvider(Protocol):
    """A compute backend. Fly Sprites first; Cloudflare Containers later."""

    def create(self, name: str, size: str) -> BoxState: ...
    def get(self, name: str) -> BoxState: ...
    def exec(self, name: str, command: str) -> ExecResult: ...
    def sleep(self, name: str) -> BoxState: ...
    def checkpoint(self, name: str, comment: str | None = None) -> str: ...
    def delete(self, name: str) -> None: ...
