"""Check ordered, fallible heterogeneous folds and move-only accumulators."""

from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal
from std.builtin.rebind import rebind_var
from datastructures import TupleFold, tuple_fold
from lifetime_probe import LifetimeProbe


def test_empty() raises:
    comptime E = Tuple[]
    comptime S = OwnedPointer[Int]
    var row = E()

    def unreachable[i: Int](var state: S, x: E.Ts[i]) raises -> S:
        raise Error("empty fold visited a field")

    var seed = tuple_fold(row, OwnedPointer(5), unreachable)
    assert_equal(seed[], 5)
    var final = TupleFold[S].apply(row, seed^, unreachable)
    assert_equal(final[], 5)


def test_order() raises:
    comptime Row = Tuple[Int, Int16, Bool, Tuple[Int, Int]]
    for i in range(-32, 33):
        var row = Row(i, Int16(i * i), i > 0, (i + 1, i + 2))

        def step[k: Int](var acc: Int, x: Row.Ts[k]) raises -> Int:
            comptime if k == 0:
                return acc * 7 - rebind[Int](x)
            elif k == 1:
                return acc * 7 - Int(rebind[Int16](x))
            elif k == 2:
                return acc * 7 - Int(rebind[Bool](x))
            else:
                ref pair = rebind[Row.Ts[3]](x)
                return acc * 7 - pair[0] - pair[1]

        var expect = ((21 - i) * 7 - i * i) * 7 - Int(i > 0)
        assert_equal(tuple_fold(row, 3, step), expect * 7 - 2 * i - 3)


def test_changing() raises:
    comptime Row = Tuple[Int, String, OwnedPointer[Int]]
    comptime Chain = TupleFold[
        Int, OwnedPointer[Int], String, Tuple[Int, String]
    ]
    var row = Row(9, " items", OwnedPointer(13))
    var calls = List[Int]()

    def step[
        i: Int
    ](var state: Chain.States[i], x: Row.Ts[i]) raises {
        mut calls
    } -> Chain.States[i + 1]:
        calls.append(i)
        comptime Out = Chain.States[i + 1]
        comptime if i == 0:
            return rebind_var[Out](
                OwnedPointer(rebind[Int](state) - rebind[Int](x))
            )
        elif i == 1:
            var value = String(rebind[OwnedPointer[Int]](state)[]) + rebind[
                String
            ](x)
            return rebind_var[Out](value^)
        else:
            var value = (
                rebind[OwnedPointer[Int]](x)[],
                rebind[String](state).copy(),
            )
            return rebind_var[Out](value^)

    var result = Chain.apply(row, 25, step)
    comptime assert type_of(result) == Tuple[Int, String]
    assert_equal(result[0], row[2][])
    assert_equal(result[1], "16 items")
    assert_equal(calls, [0, 1, 2])


def test_failure_releases_state() raises:
    comptime Row = Tuple[Int, Int, Int]
    var row = (1, 2, 4)
    for stop in range(4):
        var drops = ArcPointer(List[Int](length=1, fill=0))
        var moves = ArcPointer(0)
        var calls = 0

        def step[
            i: Int
        ](var acc: LifetimeProbe, x: Row.Ts[i]) raises {
            mut calls, stop
        } -> LifetimeProbe:
            calls += 1
            if i == stop:
                raise Error("stop")
            return acc^

        var failed = False
        try:
            var final = tuple_fold(row, LifetimeProbe(0, drops, moves), step)
            assert_equal(drops[][0], 0)
            assert_equal(final.id, 0)
        except:
            failed = True
        assert_equal(failed, stop < 3)
        assert_equal(calls, min(stop + 1, 3))
        assert_equal(drops[][0], 1)


def test_changing_failure_drops_once() raises:
    comptime Row = Tuple[Int, String, Int]
    comptime Holder = OwnedPointer[LifetimeProbe]
    comptime Chain = TupleFold[LifetimeProbe, Holder, String, Int]
    var drops = ArcPointer(List[Int](length=1, fill=0))
    var moves = ArcPointer(0)
    var calls = List[Int]()
    var row = Row(1, "stop", 3)

    def visit[
        i: Int
    ](var s: Chain.States[i], x: Row.Ts[i]) raises {mut calls} -> Chain.States[
        i + 1
    ]:
        calls.append(i)
        comptime if i == 0:
            var owner = OwnedPointer(rebind_var[LifetimeProbe](s^))
            return rebind_var[Chain.States[i + 1]](owner^)
        elif i == 1:
            raise Error(rebind[String](x))
        else:
            raise Error("unreachable")

    var failed = False
    try:
        _ = Chain.apply(row, LifetimeProbe(0, drops, moves), visit)
    except err:
        failed = True
        assert_equal(String(err), "stop")
    assert_equal(failed, True)
    assert_equal(calls, [0, 1])
    assert_equal(drops[][0], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
