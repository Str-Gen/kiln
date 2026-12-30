"""Fallible projections retain the failing position and capture callback state."""
from std.collections import ImmSpan
from std.iter import enumerate
from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import StridedView, indexed_view, project_indexed
from lifetime_probe import LifetimeProbe


def test_enumerated_and_reversed() raises:
    var values = List[Int]()
    for n in range(35):
        for step in [1, 2, 7, Int.max]:
            var src = StridedView(ImmSpan(values), step).reversed()
            var ordinary = List[Int]()
            var i = n - 1
            while i >= 0:
                if i % step == 0:
                    ordinary.append(values[i])
                i -= 1
            var events = List[Int]()

            def combine(k: Int, v: Int) raises {mut events} -> String:
                events.append(k)
                return String(v) + "/" + String(k)

            var projected = project_indexed(
                indexed_view(src, start=-13), combine
            )
            assert_equal(projected.position(), 0)
            for k, v in enumerate(ordinary, start=-13):
                assert_equal(len(projected), len(ordinary) - (k + 13))
                var result = projected.pull()
                assert_equal(result.value(), String(v) + "/" + String(k))
            assert_true(not projected.pull())
            assert_true(not projected.pull())
            assert_true(not projected.skip())
            assert_equal(projected.position(), len(ordinary))
            assert_equal(len(events), len(ordinary))
            for j in range(len(events)):
                assert_equal(events[j], j - 13)
        values.append(17 * n)


def test_errors_and_skip() raises:
    var trace = ArcPointer(List[Int]())
    var source: List[Int] = [2, 3, 7, 11, 13]

    def project(i: Int, x: Int) raises {trace} -> Int:
        trace[].append(i)
        if i == 33 or (i == 31 and len(trace[]) == 2):
            raise Error("retry")
        return x * x

    var it = project_indexed(indexed_view(Span(source), start=30), project)
    assert_equal(len(trace[]), 0)
    assert_equal(it.pull().value(), 4)
    with assert_raises():
        _ = it.pull()
    assert_equal(it.position(), 1)
    assert_equal(len(it), 4)
    assert_equal(it.pull().value(), 9)
    assert_true(it.skip())
    with assert_raises():
        _ = it.pull()
    assert_true(it.skip())
    assert_equal(it.pull().value(), 169)
    assert_true(not it.skip())
    assert_equal(trace[], [30, 31, 31, 33, 34])


def _pointer(i: Int, value: LifetimeProbe) raises -> OwnedPointer[Int]:
    return OwnedPointer(i - value.id)


def _move_only(drops: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer(0)
    var input = List[LifetimeProbe](capacity=3)
    for i in range(3):
        input.append(LifetimeProbe(i, drops, moves))
    var before = moves[]
    var it = project_indexed(
        indexed_view(ImmSpan(input), start=Int.max - 2), _pointer
    )
    for _ in range(3):
        var result = it.pull()
        var owner = result.take()
        assert_equal(owner[], Int.max - 2)
    assert_true(not it.pull())
    assert_equal(moves[], before)
    assert_equal(drops[], [0, 0, 0])
    # Keep the owner live across both counter reads despite last-use drops.
    assert_equal(input[2].id, 2)


def test_boundary_and_ownership() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    _move_only(drops)
    assert_equal(drops[], [1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
