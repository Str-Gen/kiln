"""Each field is transferred exactly once to its requested position."""
from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal
from datastructures import TuplePermutation, unpack
from lifetime_probe import LifetimeProbe


def test_empty_and_one() raises:
    var unit = TuplePermutation[].apply(Tuple[]())
    assert_equal(len(unit), 0)
    var one = TuplePermutation[0].apply((OwnedPointer(19),))
    assert_equal(one[0][], 19)


def test_pinned_reverse() raises:
    for i in range(-19, 20):
        var x = (String(i), Int16(3 * i), i % 4 == 0, UInt8(i + 23))
        var want = x.copy().reverse()
        var got = TuplePermutation[3, 2, 1, 0].apply(x^)
        assert_equal(got, want)


def _score(c: Bool, a: Int, b: OwnedPointer[Int]) -> Int:
    return a * 65537 + b[] * 3 + Int(c)


def test_different_signatures() raises:
    for i in range(1024):
        var row = (i % 31, OwnedPointer(17 * i % 257), Bool(i % 2))
        var expected = _score(row[2], row[0], row[1])
        var got = TuplePermutation[2, 0, 1].apply(row^)
        comptime assert type_of(got) == Tuple[Bool, Int, OwnedPointer[Int]]
        assert_equal(unpack(_score, got), expected)
        var back = TuplePermutation[1, 2, 0].apply(got^)
        assert_equal(back[0], i % 31)
        assert_equal(back[1][], 17 * i % 257)
        assert_equal(back[2], Bool(i % 2))


def test_equal_types() raises:
    var drops = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var fields = Tuple[
        LifetimeProbe, LifetimeProbe, LifetimeProbe, LifetimeProbe
    ](
        LifetimeProbe(0, drops, moves),
        LifetimeProbe(1, drops, moves),
        LifetimeProbe(2, drops, moves),
        LifetimeProbe(3, drops, moves),
    )
    var result = TuplePermutation[1, 3, 2, 0].apply(fields^)
    assert_equal(
        [result[0].id, result[1].id, result[2].id, result[3].id], [1, 3, 2, 0]
    )
    assert_equal(drops[], [0, 0, 0, 0])
    _ = result^
    assert_equal(drops[], [1, 1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
