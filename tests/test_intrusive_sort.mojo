"""Natural merge sorting with stable indices and independent memberships."""
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import ArcPointer
from datastructures import IntrusiveLists, ListNode, HookError
from lifetime_probe import LifetimeProbe
from list_hook_model import check_links


def test_all_ternary_keys() raises:
    for n in range(9):
        for code in range(3**n):
            var rows = List[ListNode[Int]]()
            var expected = List[Int]()
            var keys = List[Int]()
            for i in range(n):
                var x = code // (3**i) % 3
                rows.append(ListNode(x))
                keys.append(x)
            var v = IntrusiveLists(Span(rows))
            for i in range(n):
                v.push_back(0, i)
                expected.append(i)

            def before(a: Int, b: Int) {keys} -> Bool:
                return keys[a] < keys[b]

            sort[stable=True](expected, before)
            v.sort(0)
            check_links[0](v, 0, expected)
            v.sort(0)
            check_links[0](v, 0, expected)


def test_comparison_bounds() raises:
    var n = 16385
    var rows = List[ListNode[Int]](capacity=n)
    for i in range(n):
        rows.append(ListNode(i))
    var v = IntrusiveLists(Span(rows), 2)
    var calls = 0

    def before(a: Int, b: Int) {mut calls} -> Bool:
        calls += 1
        return a < b

    v.sort(0, less=before)
    with assert_raises(error=HookError.invalid_group):
        v.sort(2, less=before)
    assert_equal(calls, 0)
    var ids = List[Int](capacity=n)
    for i in range(n):
        v.push_front(0, i)
        ids.append(i)
    v.sort(0, less=before)
    assert_true(calls <= 2 * n)
    check_links[0](v, 0, ids)
    calls = 0
    v.sort(0, less=before)
    assert_equal(calls, n - 1)
    v.rotate(0, -17)
    calls = 0
    v.sort(0, less=before)
    assert_true(calls <= 2 * n)
    check_links[0](v, 0, ids)


def test_descending_stable_blocks() raises:
    for size in [1, 2, 3, 7, 32, 89, 1025]:
        var rows = List[ListNode[Int]]()
        var ids = List[Int]()
        for i in range(1025):
            rows.append(ListNode(i // size))
        var v = IntrusiveLists(Span(rows))
        for i in range(1025):
            v.push_front(0, i)
        for start in range(0, 1025, size):
            for i in range(min(start + size, 1025) - 1, start - 1, -1):
                ids.append(i)
        var calls = 0

        def before(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        v.sort(0, less=before)
        assert_true(calls <= 2050)
        check_links[0](v, 0, ids)


def _records(drops: ArcPointer[List[Int]], moves: ArcPointer[Int]) raises:
    var rows = List[ListNode[LifetimeProbe, 2]]()
    var n = len(drops[])
    for i in range(n):
        rows.append(ListNode[LifetimeProbe, 2](LifetimeProbe(i, drops, moves)))
    var v = IntrusiveLists(Span(rows), 2)
    var ids = List[Int]()
    var expected = List[Int]()
    var untouched = List[Int]()
    for k in range(n):
        var i = (31 * k) % n
        v.push_back(0, i)
        v.push_back[1](i % 2, i)
        ids.append(i)
        if i % 2:
            expected.append(i)
        else:
            untouched.append(i)

    def before(a: LifetimeProbe, b: LifetimeProbe) -> Bool:
        return a.id % 9 > b.id % 9

    def key(a: Int, b: Int) -> Bool:
        return a % 9 > b % 9

    sort[stable=True](expected, key)
    var old = moves[]
    v.sort[1](1, less=before)
    check_links[1](v, 1, expected)
    check_links[1](v, 0, untouched)
    check_links[0](v, 0, ids)
    for i in range(n):
        assert_equal(v.value(i).id, i)
        assert_equal(drops[][i], 0)
    assert_equal(moves[], old)


def test_move_only() raises:
    var drops = ArcPointer(List[Int](length=257, fill=0))
    _records(drops, ArcPointer(0))
    for n in drops[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
