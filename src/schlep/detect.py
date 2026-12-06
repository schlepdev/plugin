"""Autodetect a repo's environment and pick optimised box defaults.

The user only confirms. Nothing here reads secret values: from env files we
take variable names only.
"""
from __future__ import annotations

import json
import re
import subprocess
from dataclasses import asdict, dataclass, field
from pathlib import Path

try:  # py3.11+
    import tomllib
except ModuleNotFoundError:  # pragma: no cover
    tomllib = None  # type: ignore

CONFIG_NAME = ".schlep.toml"

SIZES = {
    "standard": {"cpus": 2, "memory_gb": 4},
    "large": {"cpus": 4, "memory_gb": 8},
    "xl": {"cpus": 8, "memory_gb": 16},
}

# lockfile / marker -> (language, package manager, install command)
MARKERS: list[tuple[str, str, str, str]] = [
    ("uv.lock", "python", "uv", "uv sync"),
    ("poetry.lock", "python", "poetry", "poetry install"),
    ("Pipfile.lock", "python", "pipenv", "pipenv install --dev"),
    ("requirements.txt", "python", "pip", "pip install -r requirements.txt"),
    ("pyproject.toml", "python", "pip", "pip install -e ."),
    ("pnpm-lock.yaml", "node", "pnpm", "pnpm install --frozen-lockfile"),
    ("bun.lockb", "node", "bun", "bun install"),
    ("bun.lock", "node", "bun", "bun install"),
    ("yarn.lock", "node", "yarn", "yarn install --frozen-lockfile"),
    ("package-lock.json", "node", "npm", "npm ci"),
    ("package.json", "node", "npm", "npm install"),
    ("Cargo.lock", "rust", "cargo", "cargo fetch"),
    ("go.sum", "go", "go", "go mod download"),
    ("Gemfile.lock", "ruby", "bundler", "bundle install"),
    ("composer.lock", "php", "composer", "composer install"),
    ("mix.lock", "elixir", "mix", "mix deps.get"),
]

CACHE_DIRS = {
    "uv": "~/.cache/uv", "pip": "~/.cache/pip", "poetry": "~/.cache/pypoetry", "pipenv": "~/.cache/pipenv",
    "npm": "~/.npm", "pnpm": "~/.local/share/pnpm/store", "yarn": "~/.cache/yarn", "bun": "~/.bun/install/cache",
    "cargo": "~/.cargo/registry", "go": "~/go/pkg/mod", "bundler": "~/.gem", "composer": "~/.cache/composer", "mix": "~/.hex",
}

SKIP_DIRS = {".git", "node_modules", ".venv", "venv", "target", "dist", "build", "__pycache__"}


@dataclass
class Detected:
    repo_url: str | None = None
    branch: str | None = None
    languages: list[str] = field(default_factory=list)
    package_managers: list[str] = field(default_factory=list)
    setup: list[str] = field(default_factory=list)
    cache_dirs: list[str] = field(default_factory=list)
    test_command: str | None = None
    uses_docker: bool = False
    devcontainer: bool = False
    services: list[str] = field(default_factory=list)
    env_var_names: list[str] = field(default_factory=list)
    tool_versions: dict[str, str] = field(default_factory=dict)
    repo_mb: float = 0.0
    size: str = "standard"
    reasons: list[str] = field(default_factory=list)

    def to_dict(self) -> dict:
        return asdict(self)


def _git(root: Path, *args: str) -> str | None:
    try:
        out = subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if out.returncode != 0:
        return None
    return out.stdout.strip() or None


def _repo_mb(root: Path, cap_files: int = 50_000) -> float:
    total, n = 0, 0
    for p in root.rglob("*"):
        if any(part in SKIP_DIRS for part in p.relative_to(root).parts):
            continue
        if p.is_file():
            total += p.stat().st_size
            n += 1
            if n >= cap_files:
                break
    return round(total / 1_048_576, 1)


def _env_names(path: Path) -> list[str]:
    names = []
    for line in path.read_text(errors="ignore").splitlines():
        m = re.match(r"\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=", line)
        if m:
            names.append(m.group(1))
    return names


def _compose_services(path: Path) -> list[str]:
    # Light parse: top-level service keys under "services:" without needing PyYAML.
    services, inside = [], False
    for line in path.read_text(errors="ignore").splitlines():
        if re.match(r"^services:\s*$", line):
            inside = True
            continue
        if inside:
            if line and not line.startswith((" ", "\t", "#")):
                break
            m = re.match(r"^  ([A-Za-z0-9_.-]+):\s*$", line)
            if m:
                services.append(m.group(1))
    return services


def _test_command(root: Path, langs: list[str]) -> str | None:
    pkg = root / "package.json"
    if pkg.exists():
        try:
            scripts = json.loads(pkg.read_text()).get("scripts", {})
            if "test" in scripts:
                return "npm test"
        except json.JSONDecodeError:
            pass
    if "python" in langs and ((root / "tests").is_dir() or (root / "pytest.ini").exists()):
        return "pytest"
    if "rust" in langs:
        return "cargo test"
    if "go" in langs:
        return "go test ./..."
    mk = root / "Makefile"
    if mk.exists() and re.search(r"^test:", mk.read_text(errors="ignore"), re.M):
        return "make test"
    return None


def detect(root: str | Path = ".") -> Detected:
    root = Path(root).resolve()
    d = Detected()
    d.repo_url = _git(root, "remote", "get-url", "origin")
    d.branch = _git(root, "symbolic-ref", "--short", "HEAD") or _git(root, "rev-parse", "--abbrev-ref", "HEAD")

    seen_langs: set[str] = set()
    for marker, lang, pm, cmd in MARKERS:
        if (root / marker).exists() and lang not in seen_langs:
            seen_langs.add(lang)
            d.languages.append(lang)
            d.package_managers.append(pm)
            d.setup.append(cmd)
            if pm in CACHE_DIRS:
                d.cache_dirs.append(CACHE_DIRS[pm])

    tv = root / ".tool-versions"
    if tv.exists():
        for line in tv.read_text().splitlines():
            parts = line.split()
            if len(parts) >= 2 and not parts[0].startswith("#"):
                d.tool_versions[parts[0]] = parts[1]
    for f, tool in ((".nvmrc", "nodejs"), (".python-version", "python")):
        if (root / f).exists():
            d.tool_versions.setdefault(tool, (root / f).read_text().strip())

    d.uses_docker = (root / "Dockerfile").exists()
    d.devcontainer = (root / ".devcontainer" / "devcontainer.json").exists() or (root / ".devcontainer.json").exists()
    for name in ("docker-compose.yml", "docker-compose.yaml", "compose.yml", "compose.yaml"):
        if (root / name).exists():
            d.uses_docker = True
            d.services = _compose_services(root / name)
            break

    for name in (".env.example", ".env.sample", ".env.template"):
        if (root / name).exists():
            d.env_var_names = _env_names(root / name)
            break

    d.test_command = _test_command(root, d.languages)
    d.repo_mb = _repo_mb(root)
    d.size, d.reasons = pick_size(d)
    return d


def pick_size(d: Detected) -> tuple[str, list[str]]:
    score, reasons = 0, []
    if d.repo_mb > 500:
        score += 2
        reasons.append(f"large repo ({d.repo_mb} MB)")
    elif d.repo_mb > 100:
        score += 1
        reasons.append(f"medium repo ({d.repo_mb} MB)")
    if len(d.services) >= 3:
        score += 2
        reasons.append(f"{len(d.services)} compose services")
    elif d.services or d.uses_docker:
        score += 1
        reasons.append("runs Docker")
    if "rust" in d.languages:
        score += 1
        reasons.append("Rust builds are CPU heavy")
    if len(d.languages) >= 3:
        score += 1
        reasons.append("polyglot repo")
    size = "xl" if score >= 4 else "large" if score >= 2 else "standard"
    if not reasons:
        reasons.append("small repo, no heavy services")
    return size, reasons


def load_config(root: str | Path = ".") -> dict | None:
    p = Path(root) / CONFIG_NAME
    if not p.exists() or tomllib is None:
        return None
    return tomllib.loads(p.read_text())


def dump_config(d: Detected) -> str:
    """Write the confirmed defaults as TOML (hand-rolled to avoid a dependency)."""

    def q(s: str) -> str:
        return json.dumps(s)

    lines = ["# Schlep box config. Generated by `schlep up`; edit freely.", "[box]"]
    lines.append(f"size = {q(d.size)}")
    if d.repo_url:
        lines.append(f"repo = {q(d.repo_url)}")
    if d.branch:
        lines.append(f"branch = {q(d.branch)}")
    lines.append("setup = [" + ", ".join(q(s) for s in d.setup) + "]")
    if d.test_command:
        lines.append(f"test = {q(d.test_command)}")
    lines.append("caches = [" + ", ".join(q(s) for s in d.cache_dirs) + "]")
    lines.append(f"docker = {'true' if d.uses_docker else 'false'}")
    lines.append("env = [" + ", ".join(q(s) for s in d.env_var_names) + "]")
    if d.tool_versions:
        lines.append("\n[tools]")
        lines += [f"{k} = {q(v)}" for k, v in d.tool_versions.items()]
    return "\n".join(lines) + "\n"


def summary(d: Detected) -> str:
    spec = SIZES[d.size]
    rows = [
        ("Repo", f"{d.repo_url or '(no git remote)'} @ {d.branch or '?'}"),
        ("Stack", ", ".join(f"{l} ({p})" for l, p in zip(d.languages, d.package_managers)) or "unknown"),
        ("Box", f"{d.size}: {spec['cpus']} vCPU, {spec['memory_gb']} GB  ({'; '.join(d.reasons)})"),
        ("Setup", " && ".join(d.setup) or "none"),
        ("Tests", d.test_command or "none found"),
        ("Docker", ("yes, services: " + ", ".join(d.services)) if d.services else ("yes" if d.uses_docker else "no")),
        ("Env vars", ", ".join(d.env_var_names) or "none (values are never read)"),
    ]
    w = max(len(k) for k, _ in rows)
    return "\n".join(f"{k.ljust(w)}  {v}" for k, v in rows)
