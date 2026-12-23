"""Independent linear model and exact-distance ordering witnesses."""

from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import Box, RTree, SpatialRecord
from datastructures.ball_tree import Point


@fieldwise_init
struct Rank(Copyable, Movable):
    var cost: Float64
    var id: Int
    var index: Int


def before(a: Rank, b: Rank) -> Bool:
    return a.cost < b.cost or (a.cost == b.cost and a.id < b.id)


def check(
    tree: RTree[Int, 2, 4],
    live: List[SpatialRecord[Int, 2]],
    p: Point[2],
    k: Int,
) raises:
    # Small integer cases give exact products and sums in binary64.
    var ranks = List[Rank]()
    for i in range(len(live)):
        ref b = live[i].box
        var total = Float64(0)
        for d in range(2):
            var gap = max(
                Float64(0), max(b.low[d] - p.coords[d], p.coords[d] - b.high[d])
            )
            total += gap * gap
        ranks.append(Rank(total, live[i].id, i))
    sort(ranks, before)
    var hits = tree.knn(p, k)
    assert_equal(len(hits), min(k, len(live)))
    for i in range(len(hits)):
        ref expected = live[ranks[i].index]
        assert_equal(hits[i].id, expected.id)
        assert_equal(hits[i].value, expected.value)
        for d in range(2):
            assert_equal(hits[i].box.low[d], expected.box.low[d])
            assert_equal(hits[i].box.high[d], expected.box.high[d])
    if len(live):
        assert_equal(tree.nearest(p).id, ranks[0].id)


def test_update_trace() raises:
    var tree = RTree[Int, 2, 4]()
    var live = List[SpatialRecord[Int, 2]]()
    var state = UInt64(20261221)
    for step in range(1500):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Float64(Int((state >> 16) % 31) - 15)
        var y = Float64(Int((state >> 32) % 29) - 14)
        if step % 500 == 499:
            tree.clear()
            live.clear()
        elif len(live) and state % 5 < 2:
            var i = Int((state >> 8) % UInt64(len(live)))
            assert_true(tree.remove(live[i].id))
            _ = live.pop(i)
        else:
            var box = Box[2](
                [x, y], [x + Float64(state % 4), y + Float64((state >> 5) % 3)]
            )
            var id = tree.insert(box, step)
            live.append(SpatialRecord[Int, 2](id, box^, step))
        check(tree, live, Point[2]([y, -x]), Int((state >> 24) % 23))
        if step % 37 == 0:
            check(tree, live, Point[2]([0, 0]), Int.max)


def test_ties_and_snapshots() raises:
    var tree = RTree[List[String], 2, 5]()
    var p = Point[2]([0, 0])
    for i in range(100):
        var x = Float64(1 if i % 2 else -1)
        _ = tree.insert(Box[2]([x, 0], [x, 1]), ["same"])
    for i in range(0, 100, 3):
        assert_true(tree.remove(i))
    var hits = tree.knn(p, 11)
    assert_equal(len(hits), 11)
    for i in range(11):
        assert_equal(hits[i].id, 1 + i + i // 2)
    hits[0].value[0] = "changed"
    assert_equal(tree.nearest(p).value[0], "same")
    var id = tree.insert(Box[2]([-1, -1], [0, 0]), ["touch"])
    assert_equal(tree.nearest(p).id, id)
    tree.clear()
    assert_equal(hits[1].value[0], "same")
    assert_true(tree.insert(Box[2]([0, 0], [0, 0]), ["new"]) > id)


def test_invalid_and_empty() raises:
    var tree = RTree[Int, 1]()
    var p = Point[1]([0])
    assert_equal(len(tree.knn(p, Int.max)), 0)
    with assert_raises():
        _ = tree.nearest(p)
    with assert_raises():
        _ = tree.knn(p, -1)
    for x in [
        bitcast[DType.float64](UInt64(0x7FF0000000000000)),
        bitcast[DType.float64](UInt64(0x7FF8000000000000)),
    ]:
        with assert_raises():
            _ = tree.knn(Point[1]([x]), 0)
        with assert_raises():
            _ = tree.nearest(Point[1]([-x]))


def test_extreme_keys() raises:
    var tiny = bitcast[DType.float64](UInt64(1))
    var huge = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tree = RTree[Int, 2, 4]()
    for y in [tiny * 2, tiny, Float64(0), -tiny]:
        _ = tree.insert(Box[2]([huge, y], [huge, y]), 1)
    var hits = tree.knn(Point[2]([-huge, 0]), 10)
    var expected = [2, 1, 3, 0]
    for i in range(4):
        assert_equal(hits[i].id, expected[i])
    for i in range(40):
        var x = tiny * Float64(40 - i)
        _ = tree.insert(Box[2]([x, 0], [x, 0]), i)
    assert_equal(tree.nearest(Point[2]([-huge, 0])).value, 39)
    assert_equal(tree.nearest(Point[2]([0, -0.0])).value, 39)
    assert_equal(tree.nearest(Point[2]([huge, 0])).id, 2)


def test_adjacent_values_at_every_normal_exponent() raises:
    # Within one binade the ULP is constant. These integer offsets
    # produce squared lengths 25, 26, 25 and 1 in units of ULP squared.
    for exponent in range(1, 2047):
        var bits = (UInt64(exponent) << 52) | UInt64(0xABCDEFFFFFFF0)
        var x = bitcast[DType.float64](bits)
        var tree = RTree[Int, 3, 4]()
        var offsets = [3, 5, 0, 1]
        var heights = [4, 0, 5, 0]
        for i in range(4):
            var a = bitcast[DType.float64](bits + UInt64(offsets[i]))
            var b = bitcast[DType.float64](bits + UInt64(heights[i]))
            var c = bitcast[DType.float64](bits + UInt64(i == 1))
            _ = tree.insert(Box[3]([a, -b, c], [a, -b, c]), i)
        var hits = tree.knn(Point[3]([x, -x, x]), 4)
        var order = [3, 0, 2, 1]
        for i in range(4):
            assert_equal(hits[i].id, order[i])


def test_pruning_and_full_overlap() raises:
    var far = RTree[Int, 1, 4]()
    var overlap = RTree[Int, 1, 4]()
    for i in range(256):
        _ = far.insert(Box[1]([Float64(i)], [Float64(i)]), i)
        _ = overlap.insert(Box[1]([-1], [1]), i)
    var p = Point[1]([0])
    var near, pruned = far._knn(p, 1)
    var tied, full = overlap._knn(p, 1)
    assert_equal(near[0].id, 0)
    assert_equal(tied[0].id, 0)
    assert_true(pruned < 256)
    var entries = 0
    for node in overlap._nodes:
        entries += len(node.entries)
    assert_equal(full, entries)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
