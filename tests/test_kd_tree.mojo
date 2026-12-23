from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import KDTree, IntPoint, IntRect


def _check(t: KDTree, p: List[IntPoint], box: IntRect) raises:
    var r = t.range_query(box)
    var expected = List[Int]()
    for i in range(len(p)):
        if (
            box.left <= p[i].x
            and p[i].x <= box.right
            and box.bottom <= p[i].y
            and p[i].y <= box.top
        ):
            expected.append(i)
    assert_true(r.visited <= len(p) and r.visited >= len(expected))
    sort(r.ids)
    assert_equal(r.ids, expected)


def _audit(
    t: KDTree, p: List[IntPoint], at: Int, depth: Int, mut seen: List[Bool]
) raises -> List[Int]:
    var ids = List[Int]()
    if at < 0:
        return ids^
    ref node = t._nodes[at]
    var id = node.site.id
    assert_true(not seen[id])
    seen[id] = True
    assert_equal(node.site.x, p[id].x)
    assert_equal(node.site.y, p[id].y)
    var left = _audit(t, p, node.left, depth + 1, seen)
    var right = _audit(t, p, node.right, depth + 1, seen)
    assert_true(len(left) == len(right) or len(left) == len(right) + 1)
    var key = p[id].x if depth % 2 == 0 else p[id].y
    for v in left:
        assert_true((p[v].x if depth % 2 == 0 else p[v].y) <= key)
    for v in right:
        assert_true((p[v].x if depth % 2 == 0 else p[v].y) >= key)
    ids.append(id)
    ids.extend(left[:])
    ids.extend(right[:])
    var min_x = p[id].x
    var max_x = min_x
    var min_y = p[id].y
    var max_y = min_y
    for i in ids:
        min_x = min(min_x, p[i].x)
        max_x = max(max_x, p[i].x)
        min_y = min(min_y, p[i].y)
        max_y = max(max_y, p[i].y)
    assert_equal(node.box.left, min_x)
    assert_equal(node.box.right, max_x)
    assert_equal(node.box.bottom, min_y)
    assert_equal(node.box.top, max_y)
    return ids^


def test_boxes_and_median_splits() raises:
    var s = UInt64(12501)
    for n in range(129):
        var p = List[IntPoint]()
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            p.append(IntPoint(Int(s % 9) - 4, Int((s >> 25) % 13) - 6))
        var t = KDTree(p)
        assert_equal(len(t), n)
        var seen = List[Bool](length=n, fill=False)
        assert_equal(len(_audit(t, p, t._root, 0, seen)), n)
        for v in seen:
            assert_true(v)
        for x in range(-5, 6):
            for y in range(-7, 8):
                _check(t, p, IntRect(x, y, x + 2, y + 2))
                _check(t, p, IntRect(x, y, x, y))
        _check(t, p, IntRect(-4, -6, 4, 6))


def test_repeated_coordinates_and_depth() raises:
    var p = List[IntPoint](length=32768, fill=IntPoint(3, -1))
    var t = KDTree(p)
    assert_equal(t.height(), 16)
    _check(t, p, IntRect(3, -1, 3, -1))
    var r = t.range_query(IntRect(4, -1, 4, -1))
    assert_equal(r.visited, 1)
    p.clear()
    var copy = t.copy()
    assert_equal(len(copy.range_query(IntRect(3, -1, 3, -1)).ids), 32768)


def test_rejections_and_empty() raises:
    var t = KDTree([])
    assert_equal(t.height(), 0)
    with assert_raises():
        _ = t.range_query(IntRect(1, 1, 0, 2))
    with assert_raises():
        _ = KDTree([IntPoint(0, Int.max)])
    with assert_raises():
        _ = t.range_query(IntRect(Int.min, 0, 0, 0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
