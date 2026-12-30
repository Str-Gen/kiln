from std.testing import assert_equal, assert_false, assert_raises, TestSuite
from datastructures import RollbackDisjointSet


def check_model(sets: RollbackDisjointSet, labels: List[Int]) raises:
    var count = 0
    for item in range(len(labels)):
        var first = True
        var size = 0
        for other in range(len(labels)):
            var connected = labels[item] == labels[other]
            assert_equal(sets.same(item, other), connected)
            if connected:
                size += 1
                if other < item:
                    first = False
        count += Int(first)
        assert_equal(sets.size(item), size)
        assert_equal(labels[sets.leader(item)], labels[item])
    assert_equal(sets.component_count(), count)
    assert_equal(sets.snapshot(), len(labels) - count)


def test_empty_singleton_and_errors() raises:
    with assert_raises():
        _ = RollbackDisjointSet(-1)
    var empty = RollbackDisjointSet(0)
    assert_equal(len(empty), 0)
    assert_equal(empty.component_count(), 0)
    empty.rollback(empty.snapshot())
    with assert_raises():
        _ = empty.leader(0)
    var sets = RollbackDisjointSet(1)
    assert_equal(sets.merge(0, 0), 0)
    assert_equal(sets.snapshot(), 0)
    for invalid in [-1, 1]:
        with assert_raises():
            _ = sets.merge(0, invalid)
        with assert_raises():
            _ = sets.merge(invalid, 0)
        with assert_raises():
            _ = sets.same(0, invalid)
        with assert_raises():
            _ = sets.same(invalid, 0)
        with assert_raises():
            _ = sets.size(invalid)
        with assert_raises():
            _ = sets.leader(invalid)
        with assert_raises():
            sets.rollback(invalid)
    assert_equal(sets.snapshot(), 0)
    assert_equal(sets.size(0), 1)


def test_nested_snapshots_copy_and_branching() raises:
    var sets = RollbackDisjointSet(6)
    _ = sets.merge(0, 1)
    var outer = sets.snapshot()
    _ = sets.merge(2, 3)
    _ = sets.merge(0, 2)
    var inner = sets.snapshot()
    _ = sets.merge(3, 1)
    _ = sets.merge(4, 4)
    assert_equal(sets.snapshot(), inner)
    var copy = sets.copy()
    copy.rollback(outer)
    _ = copy.merge(4, 1)  # Smaller left component must attach to larger right.
    assert_equal(copy.size(4), 3)
    assert_equal(sets.size(4), 1)
    sets.rollback(inner)
    assert_equal(sets.size(3), 4)
    sets.rollback(outer)
    assert_false(sets.same(0, 2))
    assert_equal(sets.size(0), 2)
    with assert_raises():
        sets.rollback(inner)
    assert_equal(sets.snapshot(), outer)
    _ = sets.merge(4, 5)
    sets.rollback(outer)
    sets.rollback(0)
    for item in range(6):
        assert_equal(sets.leader(item), item)
        assert_equal(sets.size(item), 1)
    assert_equal(copy.size(4), 3)


def test_balanced_depth_and_exact_restoration() raises:
    comptime N = 64
    var sets = RollbackDisjointSet(N)
    var width = 1
    while width < N:
        for base in range(0, N, width * 2):
            _ = sets.merge(base, base + width)
        width *= 2
    assert_equal(sets.snapshot(), N - 1)
    # Queries must not compress paths: compare the exact forest after reads.
    var parents = sets._parent_or_size.copy()
    for item in range(N):
        assert_equal(sets.size(item), N)
        assert_equal(sets.leader(item), 0)
        var depth = 0
        var node = item
        while sets._parent_or_size[node] >= 0:
            node = sets._parent_or_size[node]
            depth += 1
        if item == N - 1:
            assert_equal(depth, 6)
        assert_equal(sets._parent_or_size[item], parents[item])
    for remaining in range(N - 2, -1, -1):
        sets.rollback(remaining)
        assert_equal(sets.component_count(), N - remaining)
    for item in range(N):
        assert_equal(sets._parent_or_size[item], -1)


def test_deterministic_partition_model() raises:
    comptime N = 13
    var sets = RollbackDisjointSet(N)
    var labels = List[Int]()
    for item in range(N):
        labels.append(item)
    var states = List[List[Int]]()
    states.append(labels.copy())
    var state = UInt64(1729)
    for step in range(600):
        state = state * 1664525 + 1013904223
        if step % 5 == 0:
            var token = Int(state % UInt64(len(states)))
            sets.rollback(token)
            labels = states[token].copy()
            while len(states) > token + 1:
                _ = states.pop()
        else:
            var left = Int(state % UInt64(N))
            state = state * 1664525 + 1013904223
            var right = Int(state % UInt64(N))
            var old_label = labels[right]
            var new_label = labels[left]
            _ = sets.merge(left, right)
            if old_label != new_label:
                for item in range(N):
                    if labels[item] == old_label:
                        labels[item] = new_label
                states.append(labels.copy())
        check_model(sets, labels)


def test_make_set_survives_rollback() raises:
    var sets = RollbackDisjointSet(0)
    assert_equal(sets.make_set(), 0)
    assert_equal(sets.make_set(), 1)
    check_model(sets, [0, 1])
    _ = sets.union(0, 1)
    var before = sets.snapshot()
    var copy = sets.copy()
    assert_equal(sets.make_set(), 2)
    assert_equal(sets.make_set(), 3)
    assert_equal(sets.snapshot(), before)
    _ = sets.union(2, 3)
    assert_equal(sets.union(1, 3), sets.find_set(2))
    check_model(sets, [0, 0, 0, 0])
    sets.rollback(before)
    check_model(sets, [0, 0, 2, 3])
    sets.rollback(0)
    check_model(sets, [0, 1, 2, 3])
    check_model(copy, [0, 0])
    with assert_raises():
        _ = sets.find_set(4)
    with assert_raises():
        _ = sets.union(4, 0)
    # Every element may still be merged: history has one slot per element.
    for i in range(4, 200):
        assert_equal(sets.make_set(), i)
    for i in range(1, 200):
        _ = sets.union(0, i)
    assert_equal(sets.component_count(), 1)
    sets.rollback(100)
    assert_equal(sets.component_count(), 100)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
