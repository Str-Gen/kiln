"""Explore temporary connections, then restore the shared starting state."""
from datastructures import RollbackDisjointSet


def main() raises:
    var sets = RollbackDisjointSet(5)
    _ = sets.merge(0, 1)
    var checkpoint = sets.snapshot()
    _ = sets.merge(1, 2)
    print("Temporary branch: 0 connected to 2:", sets.same(0, 2))
    sets.rollback(checkpoint)
    print("Restored: 0 connected to 2:", sets.same(0, 2))
    _ = sets.merge(3, 4)
    print("Alternative branch components:", sets.component_count())
    sets.rollback(checkpoint)
    print("Restored components:", sets.component_count())
