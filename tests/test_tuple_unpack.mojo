"""Compare expansion with explicit calls on the pinned Tuple fields."""
from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import unpack
from lifetime_probe import LifetimeProbe


def test_empty_and_effects() raises:
    var calls = 0

    def ready() {mut calls} -> Bool:
        calls += 1
        return calls == 1

    assert_equal(unpack(ready, Tuple[]()), True)
    var trace = String()

    def visit(s: String) {mut trace}:
        trace += s

    unpack(visit, (String("ab"),))
    unpack(visit, (String("cd"),))
    assert_equal(trace, "abcd")
    assert_equal(calls, 1)


def _score(a: Int, b: OwnedPointer[Int], c: Bool) -> Int:
    return a * 65537 + b[] * 3 + Int(c)


def test_against_call() raises:
    for i in range(4096):
        var fields = (i % 31, OwnedPointer(17 * i % 257), Bool(i % 2))
        assert_equal(
            unpack(_score, fields), _score(fields[0], fields[1], fields[2])
        )
        assert_equal(fields[1][], 17 * i % 257)


def test_lifetimes() raises:
    var drops = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var pair = (
        LifetimeProbe(0, drops, moves),
        String("abc"),
        LifetimeProbe(1, drops, moves),
    )
    var base = moves[]
    var seen = List[Int]()

    def act(
        a: LifetimeProbe, b: String, c: LifetimeProbe
    ) raises {mut seen} -> OwnedPointer[Int]:
        seen.append(10 * a.id + c.id)
        if len(seen) == 1:
            raise Error("retry")
        return OwnedPointer(b.byte_length())

    with assert_raises(contains="retry"):
        _ = unpack(act, pair)
    var result = unpack(act, pair)
    assert_equal(result[], 3)
    assert_equal(seen, [1, 1])
    assert_equal(moves[], base)
    assert_equal(drops[], [0, 0])
    _ = pair^
    assert_equal(drops[], [1, 1])


def test_long_pack() raises:
    var row = (
        Int(1),
        Int(2),
        Int(3),
        Int(4),
        Int(5),
        Int(6),
        Int(7),
        Int(8),
        Int(9),
        Int(10),
        Int(11),
        Int(12),
    )

    def roll(
        a: Int,
        b: Int,
        c: Int,
        d: Int,
        e: Int,
        f: Int,
        g: Int,
        h: Int,
        i: Int,
        j: Int,
        k: Int,
        l: Int,
    ) -> Int:
        return (
            a
            + b * 2
            + c * 3
            + d * 4
            + e * 5
            + f * 6
            + g * 7
            + h * 8
            + i * 9
            + j * 10
            + k * 11
            + l * 12
        )

    assert_equal(unpack(roll, row), 650)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
