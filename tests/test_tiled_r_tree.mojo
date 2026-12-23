from std.memory import ArcPointer, bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    Box,
    BoxMove,
    SpatialRecord,
    tiled_r_tree,
    packed_r_tree,
)
from test_r_tree import audit, box2, check


def _exercise[M: Int]() raises:
    var boxes = List[Box[2]]()
    var ids = List[Int]()
    var rows = List[SpatialRecord[Int, 2]]()
    for n in range(M * M + M + 2):
        var tree = tiled_r_tree[M](boxes, ids)
        audit(tree)
        var one = packed_r_tree[M](boxes, ids)
        assert_equal(len(tree._nodes), len(one._nodes))
        for i in range(len(one._nodes)):
            assert_equal(tree._nodes[i].level, one._nodes[i].level)
            assert_equal(
                len(tree._nodes[i].entries), len(one._nodes[i].entries)
            )
        check(tree, rows, box2(n % 7, n % 9, 4, 5))
        if n % M == 0:
            check(tree, rows, box2(-1, -1, 50, 50))
        var b = box2((17 * n) % 31, (11 * n) % 23, n % 4, n % 3)
        boxes.append(b.copy())
        ids.append(3 * n)
        rows.append(SpatialRecord[Int, 2](n, b^, 3 * n))
    var tree = tiled_r_tree[M](boxes, ids)
    assert_equal(tree.insert(box2(0, 0), 45), len(ids))
    tree.relocate([BoxMove[2](0, box2(-9, -9))])
    assert_equal(tree.query(box2(-9, -9))[0].id, 0)
    for i in range(0, len(ids), 3):
        assert_true(tree.remove(i))
    audit(tree)


def test_all_occupancies_and_mutation() raises:
    _exercise[4]()
    _exercise[5]()
    _exercise[7]()
    _exercise[16]()


def test_stripes_and_stable_ties() raises:
    var boxes = List[Box[2]]()
    var ids = List[Int]()
    for i in range(64):
        boxes.append(box2(i // 4, i % 4))
        ids.append(i)
    var one = packed_r_tree[4](boxes, ids)
    var tiled = tiled_r_tree[4](boxes, ids)
    audit(tiled)
    for leaf in range(16):
        for i in range(4):
            assert_equal(
                one._nodes[leaf].entries[i].record.value().id, 4 * leaf + i
            )
            var want = 16 * (leaf // 4) + leaf % 4 + 4 * i
            assert_equal(tiled._nodes[leaf].entries[i].record.value().id, want)
    var same = List[Box[2]](length=64, fill=box2(0, 0))
    var duplicates = tiled_r_tree[4](same, ids)
    var hits = duplicates.query(same[0])
    assert_equal(len(hits), 64)
    for i in range(64):
        assert_equal(
            duplicates._nodes[i // 4].entries[i % 4].record.value().id, i
        )
    audit(duplicates)


@fieldwise_init
struct _Tracked(Copyable, Movable):
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.copies = copy.copies
        self.copies[] += 1


def test_extremes_ownership_and_preflight() raises:
    var copies = ArcPointer(0)
    var boxes = List[Box[3]]()
    var values = List[_Tracked]()
    for i in range(513):
        var x = Float64(i)
        boxes.append(Box[3]([-1.79e308, -x, x], [1.79e308, x, x]))
        values.append(_Tracked(copies))
    copies[] = 0
    var tree = tiled_r_tree[5](boxes, values)
    assert_equal(copies[], 513)
    audit(tree)
    copies[] = 0
    boxes[512].high[2] = bitcast[DType.float64](UInt64(0x7FF8000000000000))
    with assert_raises():
        _ = tiled_r_tree[5](boxes, values)
    _ = boxes.pop()
    with assert_raises():
        _ = tiled_r_tree[5](boxes, values)
    assert_equal(copies[], 0)
    values.clear()
    var selected = tree.query(Box[3]([0, 0, 500], [0, 0, 510]))
    assert_equal(len(selected), 11)
    assert_equal(copies[], 11)
    var old = packed_r_tree[5]([Box[1]([0], [1])], [String("one")])
    assert_equal(len(old), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
