from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import LevelAncestor


def _next(mut state: UInt64) -> Int:
    state = state * 6364136223846793005 + 1442695040888963407
    return Int(state >> 33)


def _check_vertex(index: LevelAncestor, parents: List[Int], vertex: Int) raises:
    # Walk up and compare every distance.
    var a = vertex
    var distance = 0
    var depth = index.depth(vertex)
    while a != -1:
        assert_equal(index.ancestor(vertex, distance).value(), a)
        assert_equal(
            index.ancestor_at_depth(vertex, depth - distance).value(), a
        )
        a = parents[a]
        distance += 1
    assert_equal(depth, distance - 1)
    assert_false(index.ancestor(vertex, distance))
    assert_false(index.ancestor(vertex, Int.max))
    assert_false(index.ancestor_at_depth(vertex, depth + 1))


def _check(parents: List[Int]) raises:
    var index = LevelAncestor(parents)
    assert_equal(len(index), len(parents))
    assert_true(len(index._ladders) <= 2 * len(parents))
    for v in range(len(parents)):
        _check_vertex(index, parents, v)


def test_every_small_forest() raises:
    # Each vertex picks an earlier parent or none, on both labelings.
    for n in range(7):
        var total = 1
        for v in range(n):
            total *= v + 1
        for code in range(total):
            var rest = code
            var parents = List[Int](length=n, fill=-1)
            var mirrored = List[Int](length=n, fill=-1)
            for v in range(n):
                var p = rest % (v + 1) - 1
                rest //= v + 1
                parents[v] = p
                if p != -1:
                    mirrored[n - 1 - v] = n - 1 - p
            _check(parents)
            _check(mirrored)


def test_shapes_around_block_sizes() raises:
    var state = UInt64(424)
    for n in [63, 64, 65, 127, 128, 129, 700]:
        for shape in range(8):
            var parents = List[Int](length=n, fill=-1)
            for v in range(1, n):
                var r = _next(state)
                if shape == 0:
                    parents[v] = v - 1
                elif shape == 1:
                    parents[v] = 0
                elif shape == 2:
                    parents[v] = (v - 1) // 2
                elif shape == 3:
                    parents[v] = v - 2 if v % 2 == 0 else v - 1
                elif shape == 4:
                    parents[v] = v - 1 if v <= n // 2 else r % (n // 2 + 1)
                elif shape == 5:
                    parents[v] = r % v
                elif shape == 6:
                    parents[v] = max(0, v - 1 - r % 3)
                elif r % 50:
                    parents[v] = max(0, v - 1 - r % 5)
            _check(parents)
            # Shuffle the labels.
            var label = List[Int](length=n, fill_with=lambda i: i)
            for i in range(n - 1, 0, -1):
                label.swap_elements(i, _next(state) % (i + 1))
            var shuffled = List[Int](length=n, fill=-1)
            for v in range(n):
                if parents[v] != -1:
                    shuffled[label[v]] = label[parents[v]]
            _check(shuffled)


def test_deep_chain_with_branches() raises:
    # A chain of 40000 with a pendant chain of 0 to 9 at every vertex.
    var spine = 40000
    var parents = List[Int](length=spine, fill_with=lambda i: i - 1)
    for v in range(0, spine, 7):
        var p = v
        for _ in range(v % 10):
            parents.append(p)
            p = len(parents) - 1
    var index = LevelAncestor(parents)
    assert_true(len(index._ladders) <= 2 * len(parents))
    for v in [0, 1, 63, 64, 65, 39999, len(parents) - 1]:
        _check_vertex(index, parents, v)
    var state = UInt64(8)
    for _ in range(20000):
        # Every spine vertex is its own depth.
        var v = _next(state) % spine
        var k = _next(state) % (v + 1)
        assert_equal(index.ancestor(v, k).value(), v - k)


def test_invalid_input_copy_and_empty() raises:
    var bad: List[List[Int]] = [[0], [1, 0], [-2], [1], [-1, 2, 1]]
    for parents in bad:
        with assert_raises():
            _ = LevelAncestor(parents)
    var empty = LevelAncestor(List[Int]())
    assert_equal(len(empty), 0)
    with assert_raises():
        _ = empty.ancestor(0, 0)
    var parents = [9, -1, 0, 1, 9]
    var index = LevelAncestor(parents[1:4])
    var copy = index.copy()
    parents[2] = 7
    assert_equal(copy.ancestor(2, 2).value(), 0)
    for v in [-1, 3, Int.min, Int.max]:
        with assert_raises():
            _ = index.ancestor(v, 0)
        with assert_raises():
            _ = index.ancestor_at_depth(v, 0)
        with assert_raises():
            _ = index.depth(v)
    with assert_raises():
        _ = index.ancestor(0, -1)
    with assert_raises():
        _ = index.ancestor_at_depth(0, -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
