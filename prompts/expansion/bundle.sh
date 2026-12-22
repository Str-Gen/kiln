#!/usr/bin/env bash
# Build branch-specific handoffs without changing either worktree's queue.
set -euo pipefail
cd "$(dirname "$0")"
out=../../build/expansion
mkdir -p "$out"
stage=$(mktemp -d "$out/.stage.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT

for alias in blue0 blue1; do
    prefix=A
    if [[ $alias == blue1 ]]; then prefix=B; fi
    queue="$alias.md"
    awk -v prefix="$prefix" '
        /^## Wave / {
            if ($3 != ++wave || count != (wave-1)*4) exit 1
        }
        /^### / {
            if ($2 != sprintf("%s%02d", prefix, ++count)) exit 1
        }
        /^\*\*Verify\*\*/ { if (++checks != count) exit 1 }
        /^\[Boost\./ { if (++refs != checks) exit 1 }
        END { if (wave != 8 || count != 32 || checks != 32 || refs != 32) exit 1 }
    ' "$queue" || { echo "Invalid expansion schedule in $queue" >&2; exit 1; }
    {
        printf 'Run the Kiln Boost expansion only on astra/%s. Follow the agreement below and execute the final assignment list in order.\n\n' "$alias"
        cat run.md
        printf '\n'
        cat ../shared.md
        printf '\n'
        cat "$queue"
    } > "$stage/$queue"
done
mv "$stage"/blue{0,1}.md "$out/"
printf 'Built build/expansion/blue0.md and build/expansion/blue1.md\n'
