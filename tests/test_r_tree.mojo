"""Structural audits and independent exhaustive scan models for RTree."""
from std.collections import Array
from std.memory import bitcast
from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import RTree, Box, SpatialRecord


def box2(x: Int, y: Int, w: Int = 0, h: Int = 0) -> Box[2]:
    return Box[2]([Float64(x), Float64(y)], [Float64(x + w), Float64(y + h)])


def visit[
    T: Copyable & Deinitable, D: Int, M: Int
](
    tree: RTree[T, D, M], index: Int, mut seen: List[Bool], mut ids: List[Int]
) raises -> Box[D]:
    assert_true(index >= 0 and index < len(tree._nodes))
    assert_false(seen[index])
    seen[index] = True
    var count = len(tree._nodes[index].entries)
    assert_true(count <= M)
    if index == tree._root:
        assert_true(count >= 1)
        if tree._nodes[index].level > 0:
            assert_true(count >= 2)
    else:
        assert_true(count >= M // 2)
    var low = tree._nodes[index].entries[0].box.low.copy()
    var high = tree._nodes[index].entries[0].box.high.copy()
    for entry in tree._nodes[index].entries:
        try:
            entry.box.validate()
        except:
            assert_true(False)
        for d in range(D):
            low[d] = min(low[d], entry.box.low[d])
            high[d] = max(high[d], entry.box.high[d])
        if tree._nodes[index].level == 0:
            assert_equal(entry.child, -1)
            assert_true(Bool(entry.record))
            var id = entry.record.value().id
            assert_true(id >= 0 and id < tree._next_id)
            for previous in ids:
                assert_true(previous != id)
            ids.append(id)
            assert_equal(tree._leaf_of.get(id).value(), index)
            for d in range(D):
                assert_equal(entry.box.low[d], entry.record.value().box.low[d])
                assert_equal(
                    entry.box.high[d], entry.record.value().box.high[d]
                )
        else:
            assert_false(Bool(entry.record))
            assert_equal(
                tree._nodes[entry.child].level, tree._nodes[index].level - 1
            )
            assert_equal(tree._nodes[entry.child].parent, index)
            var bounds = visit(tree, entry.child, seen, ids)
            for d in range(D):
                assert_equal(entry.box.low[d], bounds.low[d])
                assert_equal(entry.box.high[d], bounds.high[d])
    return Box[D](low^, high^)


def audit[
    T: Copyable & Deinitable, D: Int, M: Int
](tree: RTree[T, D, M]) raises:
    var seen = List[Bool]()
    for _ in range(len(tree._nodes)):
        seen.append(False)
    var ids = List[Int]()
    if len(tree):
        _ = visit(tree, tree._root, seen, ids)
        assert_equal(tree._nodes[tree._root].parent, -1)
    else:
        assert_equal(tree._root, -1)
    assert_equal(len(ids), len(tree))
    assert_equal(len(tree._leaf_of), len(tree))
    for index in tree._free:
        assert_false(seen[index])
        seen[index] = True
        assert_equal(len(tree._nodes[index].entries), 0)
    for flag in seen:
        assert_true(flag)


def check[
    M: Int
](
    tree: RTree[Int, 2, M], model: List[SpatialRecord[Int, 2]], query: Box[2]
) raises:
    var hits = tree.query(query)
    var expected = 0
    for record in model:
        # Deliberately independent of Box.intersects and tree traversal.
        var overlap = (
            record.box.low[0] <= query.high[0]
            and query.low[0] <= record.box.high[0]
            and record.box.low[1] <= query.high[1]
            and query.low[1] <= record.box.high[1]
        )
        var occurrences = 0
        for hit in hits:
            if hit.id == record.id:
                occurrences += 1
                assert_equal(hit.value, record.value)
                for d in range(2):
                    assert_equal(hit.box.low[d], record.box.low[d])
                    assert_equal(hit.box.high[d], record.box.high[d])
        assert_equal(occurrences, Int(overlap))
        expected += Int(overlap)
    assert_equal(len(hits), expected)
    assert_equal(len(tree), len(model))


def exercise[M: Int]() raises:
    var tree = RTree[Int, 2, M]()
    var model = List[SpatialRecord[Int, 2]]()
    var state = UInt64(20260930)
    for step in range(2000):
        state = state * UInt64(6364136223846793005) + UInt64(
            1442695040888963407
        )
        var x = Int((state >> 32) % 81) - 40
        var y = Int((state >> 24) % 71) - 35
        var b = box2(x, y, Int((state >> 8) % 9), Int(state % 7))
        if step < 300 or (state >> 16) % 5 < 3 or not len(model):
            var id = tree.insert(b, step)
            model.append(SpatialRecord[Int, 2](id, b.copy(), step))
        else:
            var at = Int(state % UInt64(len(model)))
            var id = model[at].id
            assert_true(tree.remove(id))
            assert_false(tree.remove(id))
            _ = model.pop(at)
        audit(tree)
        check(tree, model, b)
        check(tree, model, box2(-100, -100, 200, 200))
        check(tree, model, box2(x, y))
    while len(model):
        var at = len(model) // 2
        assert_true(tree.remove(model[at].id))
        _ = model.pop(at)
        audit(tree)
    assert_equal(len(tree._nodes), 0)


def test_mixed_mutations() raises:
    exercise[4]()
    exercise[5]()
    exercise[16]()


def test_duplicates_and_boundaries() raises:
    var tree = RTree[Int, 2, 4]()
    var model = List[SpatialRecord[Int, 2]]()
    for i in range(130):
        var b = box2(1, 1, 2, 2)
        var id = tree.insert(b, i)
        model.append(SpatialRecord[Int, 2](id, b^, i))
        audit(tree)
    for x in range(5):
        for y in range(5):
            check(tree, model, box2(x, y))
    for i in range(130):
        assert_true(tree.remove(i))
        _ = model.pop(0)
        audit(tree)
        check(tree, model, box2(3, 3))
    assert_false(tree.remove(-1))
    assert_false(tree.remove(999))
    assert_equal(tree.insert(box2(0, 0), 5), 130)
    tree.clear()
    assert_equal(tree.insert(box2(0, 0), 6), 131)


def test_owned_payload_copy_and_move() raises:
    var tree = RTree[List[String], 3, 4]()
    var bounds = Box[3]([0, 1, 2], [3, 4, 5])
    for i in range(60):
        var payload: List[String] = [String(i)]
        _ = tree.insert(bounds, payload^)
    var other = tree.copy()
    var moved = other^
    assert_true(moved.remove(0))
    var hits = tree.query(bounds)
    hits[0].value[0] = "changed"
    hits[0].box.low[0] = -99
    var originals = tree.query(bounds)
    for record in originals:
        assert_equal(record.value[0], String(record.id))
        assert_equal(record.box.low[0], Float64(0))
    tree.clear()
    audit(moved)
    assert_equal(len(moved), 59)
    for record in moved.to_list():
        assert_equal(record.value[0], String(record.id))
    while len(moved):
        var remaining = moved.to_list()
        assert_true(moved.remove(remaining[0].id))
        audit(moved)


def test_numeric_and_invalid_inputs() raises:
    var tree = RTree[Int, 1, 4]()
    var maximum = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var huge = Box[1]([-maximum], [maximum])
    for i in range(40):
        _ = tree.insert(huge, i)
    audit(tree)
    assert_equal(len(tree.query(Box[1]([maximum], [maximum]))), 40)
    var next_id = tree._next_id
    var bad: List[Float64] = [
        bitcast[DType.float64](UInt64(0x7FF0000000000000)),
        bitcast[DType.float64](UInt64(0xFFF0000000000000)),
        bitcast[DType.float64](UInt64(0x7FF8000000000000)),
    ]
    for x in bad:
        with assert_raises():
            _ = tree.insert(Box[1]([x], [x]), 1)
        with assert_raises():
            _ = tree.query(Box[1]([x], [x]))
    with assert_raises():
        _ = tree.insert(Box[1]([2], [1]), 0)
    assert_equal(tree._next_id, next_id)
    assert_equal(len(tree), 40)
    tree._next_id = Int.max
    with assert_raises():
        _ = tree.insert(huge, 0)
    assert_equal(len(tree), 40)
    tree.clear()
    with assert_raises():
        _ = tree.query(Box[1]([2], [1]))
    assert_equal(len(tree.query(huge)), 0)
    assert_true(huge.contains(Box[1]([0], [0])))
    assert_false(Box[1]([0], [0]).contains(huge))


def test_sorted_degenerate_and_extreme_dimensions() raises:
    var tree = RTree[Int, 4, 5]()
    var maximum = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for i in range(200):
        var x = Float64(i)
        var b = Box[4]([-maximum, x, 0, 0], [maximum, x + 1, 1, 1])
        _ = tree.insert(b, i)
        audit(tree)
    assert_equal(len(tree.query(Box[4]([0, 50, 0, 0], [0, 50, 0, 0]))), 2)
    for i in range(200):
        assert_true(tree.remove(i))
        audit(tree)


def test_arena_reuse_and_fragmented_copy() raises:
    var tree = RTree[Int, 2, 4]()
    _ = tree.insert(box2(0, 0), -1)
    var peak = 0
    for _ in range(8):
        var ids = List[Int]()
        for i in range(100):
            ids.append(tree.insert(box2(i, i, 1, 1), i))
        peak = max(peak, len(tree._nodes))
        audit(tree)
        for id in ids:
            assert_true(tree.remove(id))
        audit(tree)
        assert_equal(len(tree), 1)
        var other = tree.copy()
        audit(other)
        assert_equal(len(other.to_list()), 1)
        assert_equal(other.to_list()[0].value, -1)
        other.clear()
        assert_equal(len(tree), 1)
    # 101 records at occupancy >=2 require fewer than 101 live nodes;
    # one path's transient splits cannot justify growth with cycle count.
    assert_true(peak < 150)
    assert_equal(len(tree.query(box2(0, 0))), 1)
    tree.clear()
    assert_equal(len(tree._nodes), 0)
    assert_equal(len(tree._free), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
