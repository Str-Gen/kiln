"""Check whether two differently sized sets share a position."""

from datastructures import DynamicBitSet


def main() raises:
    var live = DynamicBitSet(65)
    var selected = DynamicBitSet(130)
    live.set(64)
    selected.set(65)
    print(live.intersects(selected))
    selected.set(64)
    print(live.intersects[4](selected))
