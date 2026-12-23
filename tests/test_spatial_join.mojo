from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal, assert_false
from datastructures import (
    Box,
    RTree,
    packed_r_tree,
    intersection_join,
    self_intersection_join,
)
from test_r_tree import box2, audit

comptime Pair = Tuple[Int, Int]


def _before(a: Pair, b: Pair) -> Bool:
    return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


def _overlap(a: Box[2], b: Box[2]) -> Bool:
    for d in range(2):
        if max(a.low[d], b.low[d]) > min(a.high[d], b.high[d]):
            return False
    return True


def _check(left: RTree[String, 2, 4], right: RTree[Int, 2, 9]) raises:
    var expected = List[Pair]()
    var a = left.to_list()
    var b = right.to_list()
    for x in a:
        for y in b:
            if _overlap(x.box, y.box):
                expected.append((x.id, y.id))
    sort[stable=True](expected, _before)
    var actual = List[Pair]()

    def save(x: Int, y: Int) {mut actual} -> Bool:
        actual.append((x, y))
        return True

    def reversed_pair(x: Int, y: Int) {mut actual} -> Bool:
        actual.append((y, x))
        return True

    assert_true(intersection_join(left, right, save))
    sort[stable=True](actual, _before)
    assert_true(actual == expected)
    actual.clear()
    assert_true(intersection_join(right, left, reversed_pair))
    sort[stable=True](actual, _before)
    assert_true(actual == expected)
    for same in [False, True]:
        expected.clear()
        actual.clear()
        for x in a:
            for y in a:
                if (not same or x.id < y.id) and _overlap(x.box, y.box):
                    expected.append((x.id, y.id))
        if same:
            assert_true(self_intersection_join(left, save))
        else:
            assert_true(intersection_join(left, left, save))
        sort[stable=True](actual, _before)
        sort[stable=True](expected, _before)
        assert_true(actual == expected)


def test_packed_incremental_churn_and_height_mismatch() raises:
    var boxes = List[Box[2]]()
    var values = List[Int]()
    var left = RTree[String, 2, 4]()
    var right = RTree[Int, 2, 9]()
    _check(left, right)
    for i in range(317):
        boxes.append(box2(i % 13, i % 7, i % 3, i % 4))
        values.append(i)
    right = packed_r_tree[9](boxes, values)
    _check(left, right)
    for i in range(173):
        assert_equal(
            left.insert(box2(i % 13, i % 9, i % 2, i % 5), String(i)), i
        )
        if i % 23 == 0:
            _check(left, right)
    for i in range(315):
        assert_true(right.remove(i))
        if i % 7 == 0:
            assert_true(left.remove(2 * (i // 7)))
        if i % 37 == 0:
            _check(left, right)
    _check(left, right)
    right.clear()
    _check(left, right)
    assert_equal(right.insert(box2(0, 0, 20, 20), 0), 317)
    _check(left, right)
    audit(left)
    audit(right)


def test_all_overlap_and_cancellation_prefixes() raises:
    var t = RTree[Int, 1, 5]()
    for i in range(29):
        _ = t.insert(Box[1]([-0.0], [0.0]), i)
    var pairs = List[Pair]()

    def save(a: Int, b: Int) {mut pairs} -> Bool:
        pairs.append((a, b))
        return True

    for same in [False, True]:
        pairs.clear()
        if same:
            assert_true(self_intersection_join(t, save))
        else:
            assert_true(intersection_join(t, t, save))
        var total = 406 if same else 841
        assert_equal(len(pairs), total)
        for limit in range(1, total + 1):
            var i = 0
            var correct = True

            def stop(
                a: Int, b: Int
            ) {mut i, mut correct, imm pairs, imm limit} -> Bool:
                correct = correct and i < len(pairs) and pairs[i] == (a, b)
                i += 1
                return i < limit

            if same:
                assert_false(self_intersection_join(t, stop))
            else:
                assert_false(intersection_join(t, t, stop))
            assert_equal(i, limit)
            assert_true(correct)
        sort[stable=True](pairs, _before)
        var at = 0
        for i in range(29):
            for j in range(i + 1 if same else 0, 29):
                assert_true(pairs[at] == (i, j))
                at += 1


def test_touch_and_duplicate_extremes() raises:
    var t = RTree[Int, 3, 4]()
    for i in range(5):
        _ = t.insert(Box[3]([-1.79e308, -2, 0], [0, 2, 0]), i)
    _ = t.insert(Box[3]([0, 2, 0], [1.79e308, 3, 8]), 5)
    _ = t.insert(Box[3]([0, 2, 9], [1.79e308, 3, 9]), 6)
    var count = 0

    def add(a: Int, b: Int) {mut count} -> Bool:
        if a >= b or b >= 6:
            return False
        count += 1
        return True

    assert_true(self_intersection_join(t, add))
    assert_equal(count, 15)


@fieldwise_init
struct _Tracked(Copyable, Movable):
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.copies = copy.copies
        self.copies[] += 1


def test_stream_without_payload_copies() raises:
    var copies = ArcPointer(0)
    var a = RTree[_Tracked, 2, 4]()
    var b = RTree[_Tracked, 2, 7]()
    for _ in range(4097):
        _ = a.insert(box2(0, 0), _Tracked(copies))
    _ = b.insert(box2(0, 0), _Tracked(copies))
    copies[] = 0
    var calls = 0

    def stop(i: Int, j: Int) {mut calls} -> Bool:
        calls += 1
        return i < 0 or j < 0

    assert_false(intersection_join(a, b, stop))
    assert_false(intersection_join(b, a, stop))
    assert_false(self_intersection_join(a, stop))
    assert_equal(calls, 3)
    assert_equal(copies[], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
