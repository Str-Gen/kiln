"""Reproducible owning ordered keys with a seeded treap."""

from datastructures import Treap


def main() raises:
    var keys = Treap[String](seed=20260930)
    for key in ["pear", "apple", "plum", "apple"]:
        _ = keys.insert(key.copy())
    print("Sorted keys:", keys.to_list())
    print("Extrema:", keys.minimum(), keys.maximum())
    var saved = keys.copy()
    _ = keys.remove("pear")
    print("After removal:", keys.to_list())
    print("Saved copy:", saved.to_list())
