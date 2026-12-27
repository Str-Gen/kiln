from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import IntrusiveLists, ListNode, HookError


def _check[
    o: MutOrigin
](view: IntrusiveLists[Int, 1, o], which: Int, expected: List[Int]) raises:
    assert_equal(view.size(which), len(expected))
    var pos = view.first(which)
    var back = view.last(which)
    for k in range(len(expected)):
        var i = expected[k]
        assert_equal(pos.value(), i)
        assert_equal(back.value(), expected[len(expected) - 1 - k])
        assert_equal(view.owner(i).value(), which)
        assert_equal(view.value(i), i * 7)
        pos = view.after(which, i)
        back = view.before(which, back.value())
    assert_false(pos)
    assert_false(back)


def test_splice_vector_model() raises:
    var records = List[ListNode[Int]]()
    var model = List[List[Int]]()
    for i in range(35):
        records.append(ListNode(i * 7))
    var view = IntrusiveLists(Span(records), 3)
    for _ in range(3):
        model.append(List[Int]())
    for i in range(35):
        view.push_back(i % 3, i)
        model[i % 3].append(i)
    var state = UInt64(85)
    for _ in range(10001):
        state = state * 6364136223846793005 + 1442695040888963407
        var a = Int(state % 3)
        var b = Int((state >> 8) % 3)
        var i = Int((state >> 16) % UInt64(len(model[a]) + 1))
        var j = Int((state >> 32) % UInt64(len(model[b]) + 1))
        var n = Int((state >> 48) % UInt64(len(model[a]) - i + 1))
        var pos: Optional[Int] = None
        if j < len(model[b]):
            pos = model[b][j]
        var start: Optional[Int] = None
        if i < len(model[a]):
            start = model[a][i]
        if a == b and i <= j < i + n:
            with assert_raises[HookError]():
                view.splice_before(b, pos, a, start, n)
        else:
            view.splice_before(b, pos, a, start, n)
            if a == b and j >= i + n:
                j -= n
            var moved = List[Int]()
            for _ in range(n):
                moved.append(model[a].pop(i))
            for k in range(n):
                model[b].insert(j + k, moved[k])
        for group in range(3):
            _check(view, group, model[group])


def test_rejections_before_any_edit() raises:
    var records = [ListNode(0), ListNode(7), ListNode(14), ListNode(21)]
    var view = IntrusiveLists(Span(records), 2)
    for i in range(3):
        view.push_back(0, i)
    view.push_back(1, 3)
    with assert_raises[HookError]():
        view.splice_before(1, None, 0, 1, 3)
    with assert_raises[HookError]():
        view.splice_before(1, 1, 0, 0, 1)
    with assert_raises[HookError]():
        view.splice_before(1, 3, 0, 3, 0)
    with assert_raises[HookError]():
        view.splice_before(1, None, 0, None, 1)
    with assert_raises[HookError]():
        view.splice_before(1, None, 0, 0, -1)
    with assert_raises[HookError]():
        view.splice_before(0, 2, 0, 0, 3)
    view.splice_before(0, None, 0, 0, 3)
    view.splice_before(1, None, 0, None, 0)
    _check(view, 0, [0, 1, 2])
    _check(view, 1, [3])
    view.splice_before(1, 3, 0, 0, 3)
    _check(view, 0, [])
    _check(view, 1, [0, 1, 2, 3])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
