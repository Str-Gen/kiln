"""Move heterogeneous subsequences and drop unselected fields once."""

from std.builtin.rebind import downcast
from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal
from datastructures import TupleSlice
from lifetime_probe import LifetimeProbe


def test_empty_and_nested() raises:
    var unit = TupleSlice[0, 0].apply(Tuple[]())
    assert_equal(len(unit), 0)
    var data = (String("x"), (42, True), OwnedPointer(71), Float32(2))
    comptime Fields = type_of(data).Ts
    var pair = TupleSlice[1, 3].apply(data^)
    comptime assert type_of(pair) == Tuple[Tuple[Int, Bool], OwnedPointer[Int]]
    comptime assert type_of(pair) == Tuple[*Fields.Slice[1, 3]()]
    assert_equal(pair[0][0], 42)
    assert_equal(pair[0][1], True)
    assert_equal(pair[1][], 71)


def test_all_slices() raises:
    comptime for first in range(5):
        comptime for stop in range(first, 5):
            for i in range(29):
                var input = (i, String(i), Int16(3 * i), i % 2 == 1)
                var out = TupleSlice[first, stop].apply(input.copy())
                assert_equal(len(out), stop - first)
                comptime for j in range(stop - first):
                    comptime assert type_of(out[j]) == type_of(input[first + j])
                    comptime Field = downcast[
                        type_of(input[first + j]), Equatable & Writable
                    ]
                    assert_equal(
                        rebind[Field](out[j]), rebind[Field](input[first + j])
                    )


def test_lifetimes() raises:
    comptime for first in range(5):
        comptime for stop in range(first, 5):
            var drops = ArcPointer(List[Int](length=4, fill=0))
            var moves = ArcPointer(0)
            var fields = (
                LifetimeProbe(0, drops, moves),
                LifetimeProbe(1, drops, moves),
                LifetimeProbe(2, drops, moves),
                LifetimeProbe(3, drops, moves),
            )
            var kept = TupleSlice[first, stop].apply(fields^)
            for i in range(4):
                assert_equal(drops[][i], Int(i < first or i >= stop))
            comptime for j in range(stop - first):
                comptime assert type_of(kept[j]) == LifetimeProbe
                assert_equal(rebind[LifetimeProbe](kept[j]).id, first + j)
            _ = kept^
            assert_equal(drops[], [1, 1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
