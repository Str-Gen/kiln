"""Compare the borrowed joint view with stdlib concatenation."""

from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import tuple_join
from lifetime_probe import LifetimeProbe


def test_empty_and_repeated() raises:
    var e = Tuple[]()
    var t = (1, String("two"))
    assert_equal(len(tuple_join(e, e)), 0)
    assert_equal(tuple_join(e, t)[0], 1)
    assert_equal(tuple_join(t, e)[1], "two")
    var both = tuple_join(t, t)
    var alias = both.copy()
    assert_equal(len(both), 4)
    assert_true(Pointer(to=alias[1]) == Pointer(to=both[3]))


def test_concat() raises:
    for i in range(-51, 52):
        var a = (String(i), Int16(i))
        var b = (i * 3, (i, i < 0))
        var expected = a.copy().concat(b.copy())
        var view = tuple_join(a, b)
        assert_equal(len(view), len(expected))
        comptime for j in range(4):
            comptime assert type_of(view[j]) == type_of(expected[j])
        assert_equal(view[0], expected[0])
        assert_equal(view[1], expected[1])
        assert_equal(view[2], expected[2])
        assert_equal(view[3][0], expected[3][0])
        assert_equal(view[3][1], expected[3][1])


def test_lifetimes() raises:
    var drops = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var a = (OwnedPointer(43), LifetimeProbe(0, drops, moves))
    var b = Tuple[LifetimeProbe](LifetimeProbe(1, drops, moves))
    var before = moves[]
    var view = tuple_join(a, b)
    assert_equal(view[0][], 43)
    assert_true(Pointer(to=view[1]) == Pointer(to=a[1]))
    assert_true(Pointer(to=view[2]) == Pointer(to=b[0]))
    assert_equal(moves[], before)
    assert_equal(drops[], [0, 0])
    _ = b^
    assert_equal(drops[], [0, 1])
    _ = a^
    assert_equal(drops[], [1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
