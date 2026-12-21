#!/usr/bin/env bash
# Build self-contained prompts from the reviewed task and shared agreement.
set -euo pipefail
cd "$(dirname "$0")"
out=../build/astra
mkdir -p "$out"
stage=$(mktemp -d "$out/.bundle.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT

tasks=([0-9][0-9]-*.md)
for index in "${!tasks[@]}"; do
    task=${tasks[index]}
    printf -v prefix '%02d-' "$((index + 1))"
    if [[ $task != "$prefix"* ]] || ! grep -Fq "($task)" README.md; then
        echo "Check numbering and schedule for $task" >&2
        exit 1
    fi
    { cat "$task"; printf '\n'; cat shared.md; } > "$stage/$task"
done
(
    cd "$stage"
    zip -q -X kiln-astra-prompts.zip "${tasks[@]}"
    unzip -tq kiln-astra-prompts.zip
)
mv "$stage"/* "$out/"
printf 'Built %d prompts in build/astra/\n' "${#tasks[@]}"
