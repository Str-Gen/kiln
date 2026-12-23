from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import Box, RTree, packed_r_tree
from datastructures.ball_tree import Point
from test_r_tree import box2

comptime Rank = Tuple[Int, Int, Int]


def _before(a: Rank, b: Rank) -> Bool:
    return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


def _check(t: RTree[Int, 2, 5], p: Point[2], w: Box[2], k: Int) raises:
    var ranks = List[Rank]()
    for row in t.to_list():
        var score = 0
        var live = True
        for d in range(2):
            var lo = Int(row.box.low[d])
            var hi = Int(row.box.high[d])
            if hi < Int(w.low[d]) or lo > Int(w.high[d]):
                live = False
            var x = Int(p.coords[d])
            var delta = x - min(hi, max(lo, x))
            score += delta * delta
        if live:
            ranks.append((score, row.id, row.value))
    sort[stable=True](ranks, _before)
    var result = t.knn_intersecting(p, w, k)
    assert_equal(len(result.records), min(k, len(ranks)))
    for i in range(len(result.records)):
        assert_equal(result.records[i].id, ranks[i][1])
        assert_equal(result.records[i].value, ranks[i][2])
    if not len(t) or k == 0:
        assert_equal(result.visited_nodes, 0)
        assert_equal(result.examined_entries, 0)
    else:
        assert_true(1 <= result.visited_nodes <= len(t._nodes) - len(t._free))
        assert_true(
            result.visited_nodes
            <= result.examined_entries
            <= 5 * result.visited_nodes
        )


def test_filtered_integer_scans() raises:
    var boxes = List[Box[2]]()
    var ids = List[Int]()
    var state = UInt64(5801)
    for i in range(337):
        boxes.append(box2(i % 13, i % 17, i % 3, i % 4))
        ids.append(3 * i)
    var tree = packed_r_tree[5](boxes, ids)
    for step in range(800):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Int(state >> 32) % 23 - 5
        var y = Int(state >> 16) % 27 - 5
        if step % 5 == 1:
            assert_true(tree.remove(step // 5))
        if step % 7 == 3:
            _ = tree.insert(box2(x, y, 2, 3), -step)
        var point = Point[2]([Float64(y), Float64(x)])
        var window = box2(x, y, step % 7, step % 11)
        _check(tree, point, window, step % 19)
        if step % 31 == 0:
            _check(tree, point, window, Int.max)
            _check(tree, point, box2(-99, -99, 200, 200), 19)


def test_ties_counters_and_no_clipping() raises:
    var boxes = List[Box[2]]()
    var ids = List[Int]()
    for i in range(1024):
        boxes.append(box2(i, 0))
        ids.append(i)
    var t = packed_r_tree[5](boxes, ids)
    var p = Point[2]([0, 0])
    var none = t.knn_intersecting(p, box2(-1, 0), Int.max)
    assert_equal(len(none.records), 0)
    assert_equal(none.visited_nodes, 1)
    assert_equal(none.examined_entries, len(t._nodes[t._root].entries))
    var one = t.knn_intersecting(p, box2(777, 0), 1)
    assert_equal(one.records[0].id, 777)
    assert_equal(one.visited_nodes, t._nodes[t._root].level + 1)
    var all = t.knn_intersecting(p, box2(0, 0, 1024), Int.max)
    assert_equal(all.visited_nodes, len(t._nodes))
    assert_equal(all.examined_entries, len(t) + len(t._nodes) - 1)
    var u = RTree[List[String], 2, 4]()
    _ = u.insert(box2(8, 0, 2, 1), ["far"])
    _ = u.insert(box2(0, 0, 10, 1), ["near"])
    var found = u.knn_intersecting(p, box2(10, 0), 2)
    assert_equal(found.records[0].id, 1)
    found.records[0].value[0] = "changed"
    assert_equal(u.nearest(p).value[0], "near")
    u.clear()
    assert_equal(found.records[1].value[0], "far")
    for i in range(129):
        _ = u.insert(box2(-1, -1, 2, 2), [String(i)])
    var tied = u.knn_intersecting(p, box2(1, 1), 5)
    assert_equal(tied.visited_nodes, len(u._nodes))
    for i in range(5):
        assert_equal(tied.records[i].id, 2 + i)


def test_extreme_keys_and_invalid_inputs() raises:
    var huge = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[DType.float64](UInt64(1))
    var w = Box[2]([huge, -tiny], [huge, tiny])
    var p = Point[2]([-huge, 0])
    var t = RTree[Int, 2, 4]()
    var none = t.knn_intersecting(p, w, 3)
    assert_equal(none.visited_nodes, 0)
    with assert_raises():
        _ = t.knn_intersecting(p, w, -1)
    for x in [
        bitcast[DType.float64](UInt64(0x7FF8000000000000)),
        bitcast[DType.float64](UInt64(0x7FF0000000000000)),
    ]:
        with assert_raises():
            _ = t.knn_intersecting(Point[2]([x, 0]), w, 0)
        with assert_raises():
            _ = t.knn_intersecting(p, Box[2]([0, 0], [x, 1]), 0)
    with assert_raises():
        _ = t.knn_intersecting(p, box2(1, 1, -1), 0)
    for y in [tiny * 2, tiny, -tiny, Float64(0)]:
        _ = t.insert(Box[2]([huge, y], [huge, y]), 0)
    var hits = t.knn_intersecting(p, w, Int.max)
    assert_equal(len(hits.records), 3)
    for i in range(3):
        assert_equal(hits.records[i].id, [3, 1, 2][i])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
