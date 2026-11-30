#!/usr/bin/env python3
"""Calcula y aplica la siguiente versión semántica del proyecto.

Reglas:
  - La versión vive en tags `vMAJOR.MINOR.PATCH`, `Cargo.toml` y
    `app/pubspec.yaml`.
  - Sólo se bumps si el cambio toca código compilado o de app:
    app/, src/, Cargo.toml, Cargo.lock, pubspec.yaml, scripts/ o workflows.
    Los cambios puramente documentales NO generan versión nueva.
  - `feat!` o `BREAKING CHANGE` -> major; `feat` -> minor; resto -> patch.

Escribe CHANGELOG.md con la evidencia (tipo, commits y archivos tocados) y
emite salidas listas para GitHub Actions:
  version=... bump=... previous=... reason=... rebuild=...
"""

from __future__ import annotations

import argparse
import datetime as dt
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REBUILD_PREFIXES = (
    "app/",
    "src/",
    "tests/",
    "scripts/",
    ".github/workflows/",
)
REBUILD_FILES = {"Cargo.toml", "Cargo.lock", "app/pubspec.yaml"}
BREAKING = re.compile(r"^feat(\(.+\))?!:|BREAKING CHANGE", re.I)
FEATURE = re.compile(r"^feat(\(.+\))?:", re.I)


def run(*args: str) -> str:
    return subprocess.run(
        args, cwd=ROOT, check=True, capture_output=True, text=True
    ).stdout.strip()


def latest_tag() -> str:
    tags = run("git", "tag", "--sort=-v:refname")
    return tags.splitlines()[0] if tags else ""


def parse_version(tag: str) -> tuple[int, int, int]:
    match = re.match(r"^v?(\d+)\.(\d+)\.(\d+)$", tag)
    if not match:
        return (0, 0, 0)
    return tuple(int(part) for part in match.groups())  # type: ignore[return-value]


def bump_version(current: tuple[int, int, int], kind: str) -> tuple[int, int, int]:
    major, minor, patch = current
    if kind == "major":
        return (major + 1, 0, 0)
    if kind == "minor":
        return (major, minor + 1, 0)
    return (major, minor, patch + 1)


def base_revision(tag: str) -> str:
    """Devuelve el rango a inspeccionar; sin tag se usa el commit raíz."""
    if tag:
        return f"{tag}..HEAD"
    root = run("git", "rev-list", "--max-parents=0", "HEAD").splitlines()
    return f"{root[0]}..HEAD" if root else "HEAD"


def commits_since(tag: str) -> list[tuple[str, str]]:
    # Sin tag se incluye también el commit raíz (queue inicial del proyecto).
    rev = "HEAD" if not tag else base_revision(tag)
    lines = run("git", "log", rev, "--pretty=format:%h%x1f%s").splitlines()
    result: list[tuple[str, str]] = []
    for line in lines:
        if "\x1f" in line:
            sha, subject = line.split("\x1f", 1)
            result.append((sha, subject))
    return result


def changed_files(tag: str) -> list[str]:
    # Sin tag es el release inicial: se considera todo el árbol versionado.
    if not tag:
        return [line for line in run("git", "ls-files").splitlines() if line]
    rev = base_revision(tag)
    out = run("git", "diff", "--name-only", rev)
    return [line for line in out.splitlines() if line]


def requires_rebuild(files: list[str]) -> bool:
    return any(
        path.startswith(REBUILD_PREFIXES) or path in REBUILD_FILES for path in files
    )


def decide_kind(commits: list[tuple[str, str]]) -> str:
    subjects = [subject for _, subject in commits]
    if any(BREAKING.search(subject) for subject in subjects):
        return "major"
    if any(FEATURE.search(subject) for subject in subjects):
        return "minor"
    return "patch"


def update_version_files(version: str, build: int) -> None:
    cargo = ROOT / "Cargo.toml"
    text = cargo.read_text()
    text = re.sub(r'^version = "[^"]+"', f'version = "{version}"', text, count=1, flags=re.M)
    cargo.write_text(text)

    pubspec = ROOT / "app" / "pubspec.yaml"
    text = pubspec.read_text()
    text = re.sub(r"^version: .+$", f"version: {version}+{build}", text, count=1, flags=re.M)
    pubspec.write_text(text)

    generated = ROOT / "app" / "lib" / "version.dart"
    generated.write_text(
        "// Generado por scripts/version_release.py — no editar a mano.\n"
        f"const String appVersion = '{version}';\n"
        f"const int appBuild = {build};\n"
    )


def append_changelog(
    version: str,
    kind: str,
    previous: str,
    commits: list[tuple[str, str]],
    files: list[str],
) -> None:
    path = ROOT / "CHANGELOG.md"
    today = dt.date.today().isoformat()
    if not path.exists():
        path.write_text(
            "# Changelog\n\n"
            "Versionado semántico. Cada entrada registra el tipo de cambio que "
            "produjo el bump y la evidencia (commits y archivos tocados).\n\n"
        )
    evidence = "\n".join(
        f"- `{sha}` {subject}" for sha, subject in commits[:30]
    ) or "- (sin commits)"
    touched = "\n".join(f"- `{name}`" for name in files[:30]) or "- (sin cambios)"
    section = (
        f"## v{version} — {today}\n\n"
        f"- **Tipo de cambio:** `{kind}` (anterior: `{previous or 'sin tag'}`)\n"
        f"- **Motivo del bump:** "
        + ("cambio incompatible (`feat!`/`BREAKING CHANGE`)" if kind == "major"
           else "nueva funcionalidad (`feat`)" if kind == "minor"
           else "corrección/ajuste que requiere recompilación")
        + "\n"
        f"- **Commits que generaron esta versión:**\n{evidence}\n"
        f"- **Archivos tocados:**\n{touched}\n"
        "- **Verificación requerida antes del release:** `cargo test`, "
        "`flutter analyze`, `flutter test`, `flutter build apk --release`\n\n"
    )
    with path.open("a") as handle:
        handle.write(section)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true", help="escribe archivos")
    args = parser.parse_args()

    tag = latest_tag()
    previous = tag.lstrip("v")
    commits = commits_since(tag)
    files = changed_files(tag)
    rebuild = requires_rebuild(files)

    if not rebuild:
        kind = "none"
        version = previous or "0.0.0"
    else:
        kind = decide_kind(commits)
        version = ".".join(
            str(part) for part in bump_version(parse_version(tag), kind)
        )

    build = int(run("git", "rev-list", "--count", "HEAD"))
    if args.apply and kind != "none":
        update_version_files(version, build)
        append_changelog(version, kind, previous, commits, files)

    print(f"version={version}")
    print(f"bump={kind}")
    print(f"previous={previous}")
    print(f"reason={'cambio de app/compiled' if rebuild else 'solo documentacion'}")
    print(f"rebuild={'true' if rebuild else 'false'}")
    print(f"build={build}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
