import json
import subprocess

from schlep import detect as det


def _repo(tmp_path, files: dict[str, str]):
    for name, body in files.items():
        p = tmp_path / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(body)
    subprocess.run(["git", "init", "-q", "-b", "main", str(tmp_path)], check=True)
    subprocess.run(["git", "-C", str(tmp_path), "remote", "add", "origin", "https://github.com/acme/app.git"], check=True)
    return tmp_path


def test_python_uv_repo(tmp_path):
    root = _repo(tmp_path, {"uv.lock": "", "pyproject.toml": "", "tests/test_x.py": "",
                            ".env.example": "DATABASE_URL=postgres://secret\nexport API_KEY=abc\n# c\n",
                            ".python-version": "3.13\n"})
    d = det.detect(root)
    assert d.repo_url == "https://github.com/acme/app.git"
    assert d.languages == ["python"] and d.package_managers == ["uv"]
    assert d.setup == ["uv sync"]
    assert d.cache_dirs == ["~/.cache/uv"]
    assert d.test_command == "pytest"
    assert d.env_var_names == ["DATABASE_URL", "API_KEY"]
    assert "secret" not in json.dumps(d.to_dict())  # values are never read
    assert d.tool_versions == {"python": "3.13"}
    assert d.size == "standard"


def test_node_compose_polyglot_goes_bigger(tmp_path):
    compose = "services:\n  web:\n    image: x\n  db:\n    image: postgres\n  redis:\n    image: redis\n"
    root = _repo(tmp_path, {"pnpm-lock.yaml": "", "package.json": json.dumps({"scripts": {"test": "vitest"}}),
                            "docker-compose.yml": compose, "Cargo.lock": "", "go.sum": ""})
    d = det.detect(root)
    assert d.languages == ["node", "rust", "go"]
    assert d.setup[0] == "pnpm install --frozen-lockfile"
    assert d.services == ["web", "db", "redis"]
    assert d.test_command == "npm test"
    assert d.size == "xl"


def test_config_roundtrip(tmp_path):
    root = _repo(tmp_path, {"requirements.txt": ""})
    d = det.detect(root)
    (root / det.CONFIG_NAME).write_text(det.dump_config(d))
    cfg = det.load_config(root)
    assert cfg["box"]["size"] == "standard"
    assert cfg["box"]["setup"] == ["pip install -r requirements.txt"]
    assert "Repo" in det.summary(d)


def test_cli_dry_run(tmp_path, capsys):
    from schlep.cli import main

    root = _repo(tmp_path, {"go.sum": ""})
    main(["up", "--path", str(root), "--dry-run", "--size", "large"])
    body = json.loads(capsys.readouterr().out)
    assert body == {"label": "main", "size": "large", "repo_url": "https://github.com/acme/app.git",
                    "branch": "main", "setup": ["go mod download"], "cache_dirs": ["~/go/pkg/mod"]}
