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


def _churn[M: Int]() raises:
    var n = M * M + 3
    var boxes = List[Box[2]]()
    var ids = List[Int]()
    var model = List[SpatialRecord[Int, 2]]()
    for i in range(n):
        var b = box2(0, 0, 3, 3) if i % 4 else box2(i, -i)
        boxes.append(b.copy())
        ids.append(i)
        model.append(SpatialRecord[Int, 2](i, b^, i))
    var tree = packed_r_tree[M](boxes, ids)
    var state = UInt64(3201)
    var next_id = n
    for step in range(512):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Int((state >> 32) % 23) - 11
        var b = box2(x, -x, step % 4, step % 3)
        if step % 7 == 0:
            b = box2(0, 0, 3, 3)
        if len(model) and (len(model) > 85 or (state >> 16) % 2 == 0):
            var i = Int(state % UInt64(len(model)))
            var removed = model.pop(i)
            assert_true(tree.remove(removed.id))
            assert_false(tree.remove(removed.id))
        else:
            assert_equal(tree.insert(b, -step), next_id)
            model.append(SpatialRecord[Int, 2](next_id, b.copy(), -step))
            next_id += 1
        audit(tree)
        check(tree, model, b)
        check(tree, model, box2(3, 3))
        if step % 17 == 0:
            check(tree, model, box2(-1000, -1000, 2000, 2000))


def test_mixed_after_packing() raises:
    _churn[4]()
    _churn[5]()
    _churn[16]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
