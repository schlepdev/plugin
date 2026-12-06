from .base import BoxState, ExecResult


class FakeProvider:
    """In-memory provider for tests and local dev without a Fly account."""

    def __init__(self) -> None:
        self.boxes: dict[str, BoxState] = {}
        self.commands: dict[str, list[str]] = {}
        self.checkpoints: dict[str, list[str]] = {}

    def create(self, name: str, size: str) -> BoxState:
        st = BoxState(name=name, status="running", url=f"https://{name}.fake.schlep.dev")
        self.boxes[name] = st
        return st

    def get(self, name: str) -> BoxState:
        return self.boxes.get(name, BoxState(name=name, status="missing"))

    def exec(self, name: str, command: str) -> ExecResult:
        self.commands.setdefault(name, []).append(command)
        self.boxes[name].status = "running"
        return ExecResult(exit_code=0, stdout="")

    def sleep(self, name: str) -> BoxState:
        self.boxes[name].status = "sleeping"
        return self.boxes[name]

    def checkpoint(self, name: str, comment: str | None = None) -> str:
        cps = self.checkpoints.setdefault(name, [])
        cps.append(comment or "")
        return f"cp-{len(cps)}"

    def delete(self, name: str) -> None:
        self.boxes.pop(name, None)
