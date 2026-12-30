from std.testing import assert_equal, assert_false, assert_raises, TestSuite

from datastructures import DisjointSet


def test_empty_and_invalid() raises:
    var empty = DisjointSet(0)
    assert_equal(len(empty), 0)
    assert_equal(empty.component_count(), 0)
    with assert_raises():
        _ = DisjointSet(-1)
    with assert_raises():
        _ = empty.leader(0)
    var sets = DisjointSet(3)
    with assert_raises():
        _ = sets.merge(0, 3)
    with assert_raises():
        _ = sets.same(-1, 0)
    with assert_raises():
        _ = sets.size(3)
    assert_equal(sets.component_count(), 3)
    assert_equal(sets.size(0), 1)


def test_merges_and_copy() raises:
    var sets = DisjointSet(6)
    _ = sets.merge(0, 1)
    _ = sets.merge(2, 3)
    _ = sets.merge(0, 2)
    _ = sets.merge(1, 3)
    _ = sets.merge(4, 4)
    assert_equal(sets.size(3), 4)
    assert_equal(sets.component_count(), 3)
    assert_false(sets.same(0, 5))
    var other = sets.copy()
    _ = other.merge(0, 5)
    assert_equal(other.size(5), 5)
    assert_equal(sets.size(5), 1)


def test_against_partition_model() raises:
    # Independent, deliberately slow label-replacement model.
    comptime N = 31
    var sets = DisjointSet(N)
    var labels = List[Int]()
    for item in range(N):
        labels.append(item)
    var state = UInt64(1729)
    var count = N
    for _ in range(200):
        state = state * 1664525 + 1013904223
        var left = Int(state % UInt64(N))
        state = state * 1664525 + 1013904223
        var right = Int(state % UInt64(N))
        var old_label = labels[right]
        var new_label = labels[left]
        if old_label != new_label:
            count -= 1
            for item in range(N):
                if labels[item] == old_label:
                    labels[item] = new_label
        _ = sets.merge(left, right)
        assert_equal(sets.component_count(), count)
        for item in range(N):
            var expected_size = 0
            for other in range(N):
                var expected = labels[item] == labels[other]
                assert_equal(sets.same(item, other), expected)
                if expected:
                    expected_size += 1
            assert_equal(sets.size(item), expected_size)


def test_make_set_and_textbook_names() raises:
    # Grow from empty and compare with labels after every step.
    var sets = DisjointSet(0)
    var labels = List[Int]()
    var state = UInt64(99)
    for step in range(300):
        state = state * 1664525 + 1013904223
        if len(labels) < 2 or state % 5 == 0:
            assert_equal(sets.make_set(), len(labels))
            labels.append(1000 + step)
        else:
            var left = Int((state >> 8) % UInt64(len(labels)))
            var right = Int((state >> 24) % UInt64(len(labels)))
            var root = sets.union(left, right)
            assert_equal(root, sets.find_set(left))
            assert_equal(root, sets.leader(right))
            var old = labels[right]
            var new = labels[left]
            for i in range(len(labels)):
                if labels[i] == old:
                    labels[i] = new
        var count = 0
        for i in range(len(labels)):
            var first = True
            var size = 0
            for j in range(len(labels)):
                var expected = labels[i] == labels[j]
                assert_equal(sets.find_set(i) == sets.find_set(j), expected)
                size += Int(expected)
                if expected and j < i:
                    first = False
            count += Int(first)
            assert_equal(sets.size(i), size)
        assert_equal(len(sets), len(labels))
        assert_equal(sets.component_count(), count)
    with assert_raises():
        _ = sets.find_set(len(sets))
    with assert_raises():
        _ = sets.union(0, len(sets))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
