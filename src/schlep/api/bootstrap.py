"""Commands run on a fresh box.

Compliance: Claude Code is installed with Anthropic's official installer and is
never modified. Sign-in happens later, by the user, on the box (`/schlep:login`).
Schlep never reads or copies ~/.claude credentials.
"""
import shlex

CLAUDE_INSTALL = "curl -fsSL https://claude.ai/install.sh | bash"


def bootstrap_commands(repo_url: str | None, branch: str | None, setup: list[str]) -> list[str]:
    cmds = [CLAUDE_INSTALL]
    if repo_url:
        b = f" --branch {shlex.quote(branch)}" if branch and branch != "HEAD" else ""
        cmds.append(f"test -d ~/work/.git || git clone{b} {shlex.quote(repo_url)} ~/work")
        cmds += [f"cd ~/work && {c}" for c in setup]
    return cmds
