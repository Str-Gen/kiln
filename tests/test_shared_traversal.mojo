"""Forking a cursor retains its list and gives each copy an independent position."""
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import SharedTraversal, ViewError
from lifetime_probe import LifetimeProbe


def test_all_fork_positions() raises:
    var model = List[Int]()
    for n in range(34):
        for p in range(n + 1):
            var a = SharedTraversal(model.copy())
            for i in range(p):
                assert_equal(next(a), model[i])
            var b = a.copy()
            assert_equal(len(a), n - p)
            assert_equal(b.bounds()[1].value(), n - p)
            for i in range(p, n):
                assert_equal(a[i - p], model[i])
                assert_equal(next(b), model[i])
                assert_equal(b.bounds()[0], n - i - 1)
            assert_equal(len(a), n - p)
            var seen = List[Int]()
            for value in a:
                seen.append(value)
            assert_equal(seen, model[p:])
            assert_equal(len(a), n - p)
            for _ in range(2):
                with assert_raises():
                    _ = next(b)
            for bad in [Int.min, -1, n - p, Int.max]:
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = a[bad]
        model.append(11 * n - 19)


def _escape(
    destroyed: ArcPointer[List[Int]], moves: ArcPointer[Int]
) raises -> SharedTraversal[LifetimeProbe]:
    var source = List[LifetimeProbe](capacity=8)
    for i in range(8):
        source.append(LifetimeProbe(i, destroyed, moves))
    var before = moves[]
    var it = SharedTraversal(source^)
    assert_equal(it.__next__().id, 0)
    var fork = it.copy()
    assert_equal(it.__next__().id, 1)
    assert_equal(it.__next__().id, 2)
    assert_equal(moves[], before)
    return fork^


def _drain(var it: SharedTraversal[LifetimeProbe]) raises:
    var expected = 1
    var alias = it.copy()
    for entry in it:
        assert_equal(entry.id, expected)
        assert_equal(alias[expected - 1].id, expected)
        expected += 1
    assert_equal(expected, 8)
    assert_equal(alias.__next__().id, 1)


def test_lifetime() raises:
    var drops = ArcPointer(List[Int](length=8, fill=0))
    var moves = ArcPointer(0)
    var it = _escape(drops, moves)
    var before = moves[]
    assert_equal(drops[], List[Int](length=8, fill=0))
    _drain(it.copy())
    assert_equal(drops[], List[Int](length=8, fill=0))
    _drain(it^)
    assert_equal(moves[], before)
    assert_equal(drops[], List[Int](length=8, fill=1))


def test_address_and_detached_copy() raises:
    var items: List[List[Int]] = [[1, 2], [3]]
    var a = SharedTraversal(items^)
    var b = a.copy()
    assert_equal(Int(Pointer(to=a[0])), Int(Pointer(to=b[0])))
    var v = next(a)
    v.append(9)
    assert_equal(b[0], [1, 2])
    assert_equal(a[0], [3])


def test_generic_ownership() raises:
    var cursor = SharedTraversal[Int]([2, 4, 8])
    _ = next(cursor)
    var fork = iter(cursor)
    var transferred = iter(cursor^)
    assert_equal(next(fork), 4)
    assert_equal(next(fork), 8)
    assert_equal(next(transferred), 4)
    assert_equal(next(transferred), 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
