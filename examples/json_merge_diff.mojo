"""Generate and verify a change between two configurations."""
from datastructures import (
    JSONDocument,
    json_merge_diff,
    json_merge_patch,
    json_equal,
)


def main() raises:
    var old = JSONDocument('{"host":"db","port":8000,"test":true}'.as_bytes())
    var goal = JSONDocument('{"port":8080,"host":"db"}'.as_bytes())
    var patch = json_merge_diff(old, goal)
    print(patch.key(0, 0), patch.key(0, 1))
    print(json_equal(json_merge_patch(old, patch), goal))
