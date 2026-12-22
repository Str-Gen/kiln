from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import Box, RTree, SpatialRecord, packed_r_tree
from test_r_tree import audit, check, box2


def _exercise[M: Int]() raises:
    for n in [0, 1, M - 1, M, M + 1, 2 * M + 1, M * M - 1, M * M, M * M + 1]:
        var boxes = List[Box[2]]()
        var values = List[Int]()
        var model = List[SpatialRecord[Int, 2]]()
        var dynamic = RTree[Int, 2, M]()
        for i in range(n):
            var b = box2(i * 7 % 11, i * 3 % 7, i % 2, i % 3)
            boxes.append(b.copy())
            values.append(i + 8)
            model.append(SpatialRecord[Int, 2](i, b.copy(), i + 8))
            assert_equal(dynamic.insert(b, i + 8), i)
        var tree = packed_r_tree[M](boxes, values)
        audit(tree)
        for q in [box2(0, 0, 20, 20), box2(2, 2, 2, 4), box2(0, 0)]:
            check(tree, model, q)
            check(dynamic, model, q)
        assert_equal(tree.insert(box2(0, 0), 3), n)
        assert_true(tree.remove(n))
        for i in range(n):
            assert_true(tree.remove(i))
            audit(tree)
        assert_equal(len(tree), 0)


def test_packed() raises:
    _exercise[4]()
    _exercise[5]()
    _exercise[16]()
    var a: List[Box[2]] = [box2(1, 2), box2(1, 2)]
    var b: List[String] = ["a", "b"]
    var t = packed_r_tree[4](a, b)
    b.clear()
    assert_equal(len(t.query(a[0])), 2)
    with assert_raises():
        _ = packed_r_tree[4](a, b)
    a[0] = box2(0, 0, -1)
    b = ["a", "b"]
    with assert_raises():
        _ = packed_r_tree[4](a, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
