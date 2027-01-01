"""Run one shard of the default `test` task, reporting every failure.

Usage: python tests/run_shard.py SHARD TOTAL [JOBS]

Each command comes from pixi.toml, so per-test compiler flags are kept.
Run inside the Pixi environment.
"""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys
import time
import tomllib

ROOT = Path(__file__).resolve().parent.parent


def commands(tasks: dict) -> list[tuple[str, str]]:
    """Expand `test` into its leaf commands, each listed once."""
    seen: set[str] = set()
    found: list[tuple[str, str]] = []

    def visit(name: str) -> None:
        if name in seen:
            return
        seen.add(name)
        task = tasks[name]
        if isinstance(task, str):
            task = {"cmd": task}
        for dependency in task.get("depends-on", []):
            visit(dependency)
        if "cmd" in task:
            found.append((name, task["cmd"]))

    visit("test")
    return sorted(found)


def run(item: tuple[str, str]) -> tuple[str, int, float, str]:
    name, command = item
    start = time.monotonic()
    done = subprocess.run(
        command,
        shell=True,
        cwd=ROOT,
        text=True,
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    return name, done.returncode, time.monotonic() - start, done.stdout


def main() -> int:
    shard, total = int(sys.argv[1]), int(sys.argv[2])
    jobs = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    if not 0 <= shard < total:
        raise SystemExit("SHARD must be in [0, TOTAL)")
    with open(ROOT / "pixi.toml", "rb") as manifest:
        tasks = tomllib.load(manifest)["tasks"]
    selected = commands(tasks)[shard::total]
    if not selected:
        raise SystemExit("No tests in this shard")
    failures = []
    with ThreadPoolExecutor(jobs) as pool:
        for name, code, seconds, output in pool.map(run, selected):
            print(f"{'ok  ' if code == 0 else 'FAIL'} {seconds:6.1f}s {name}", flush=True)
            if code:
                failures.append(name)
                print(output, flush=True)
    print(f"{len(selected) - len(failures)} passed, {len(failures)} failed")
    for name in failures:
        print(f"::error::{name} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
