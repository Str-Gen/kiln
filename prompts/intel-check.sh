#!/usr/bin/env bash
# Launch from a worker tree on nuccore. The caller can background this process.
set -euo pipefail
(( $# >= 2 )) || { echo "usage: $0 commit pixi-task [task ...]" >&2; exit 2; }
rev=$(git rev-parse --verify "$1^{commit}")
shift
root=$(git rev-parse --show-toplevel)
cd "$root"
mkdir -p profiling/intel
run=$(mktemp -d "$root/profiling/intel/$rev.XXXXXXXX")
echo "$run"
trap 'echo $? > "$run/status"' EXIT
exec >"$run/log" 2>&1
date -u
hostname
git show -s --format='%H %T' "$rev"
printf ' %q' "$@"
echo
exec 9>"$HOME/.kiln-cpu.lock"
flock 9
tmp=$(mktemp -d)
trap 'rc=$?; rm -rf -- "$tmp"; echo "$rc" > "$run/status"' EXIT
git archive "$rev" | tar -xf - -C "$tmp"
cd "$tmp"
sha256sum pixi.lock
pixi run --locked mojo --version
for task; do
    echo "Running $task"
    pixi run --locked "$task"
done
date -u
