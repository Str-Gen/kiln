"""Observe specialized field pairs, ordered errors and zero transfers."""

from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import tuple_pairs
from lifetime_probe import LifetimeProbe


def test_empty() raises:
    comptime Unit = Tuple[]
    var e = Unit()

    def unreachable[i: Int](a: Unit.Ts[i], b: Unit.Ts[i]) raises:
        raise Error("empty tuple visited")

    tuple_pairs(e, e, unreachable)


def test_different_shapes() raises:
    comptime A = Tuple[Int, String, Tuple[Bool, Int]]
    comptime B = Tuple[String, Int16, OwnedPointer[Int]]
    for n in range(40):
        var a = A(n, String(n), (n % 2 == 0, n + 4))
        var b = B(String(n + 11), Int16(3 * n), OwnedPointer(n + 1))
        var log = List[Int]()

        def compare[i: Int](x: A.Ts[i], y: B.Ts[i]) raises {mut log}:
            comptime if i == 0:
                log.append(rebind[Int](x) + rebind[String](y).byte_length())
            elif i == 1:
                log.append(
                    rebind[String](x).byte_length() + Int(rebind[Int16](y))
                )
            else:
                ref pair = rebind[A.Ts[2]](x)
                log.append(pair[1] + Int(pair[0]) - rebind[B.Ts[2]](y)[])

        tuple_pairs(a, b, compare)
        assert_equal(
            log,
            [
                a[0] + b[0].byte_length(),
                a[1].byte_length() + Int(b[1]),
                3 + Int(n % 2 == 0),
            ],
        )
        assert_equal(b[2][], n + 1)


def test_prefix_on_failure() raises:
    comptime T = Tuple[Int, Int, Int, Int]
    var a = (2, 3, 5, 7)
    var b = (19, 17, 13, 11)
    for stop in range(5):
        var log = List[Int]()
        var failed = False

        def pair[i: Int](x: T.Ts[i], y: T.Ts[i]) raises {mut log, stop}:
            log.append(100 * x + y)
            if i == stop:
                raise Error("stop")

        try:
            tuple_pairs(a, b, pair)
        except:
            failed = True
        assert_equal(failed, stop < 4)
        assert_equal(log, [219, 317, 513, 711][: min(stop + 1, 4)])


def test_same_owner() raises:
    var drops = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var a = (LifetimeProbe(0, drops, moves), LifetimeProbe(1, drops, moves))
    comptime T = type_of(a)
    var before = moves[]
    var seen = 0

    def check[i: Int](x: T.Ts[i], y: T.Ts[i]) raises {mut seen}:
        assert_equal(x.id, i)
        assert_true(Pointer(to=x) == Pointer(to=y))
        seen += 1

    tuple_pairs(a, a, check)
    assert_equal(seen, 2)
    assert_equal(moves[], before)
    assert_equal(drops[], [0, 0])
    _ = a^
    assert_equal(drops[], [1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
