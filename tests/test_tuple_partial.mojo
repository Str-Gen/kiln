"""Compare reusable prefix bindings to direct calls and stdlib concat."""
from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import bind_front, unpack
from lifetime_probe import LifetimeProbe


def _mix(a: Int, b: String, c: Bool, d: UInt8) -> Int:
    return a * 65537 + b.byte_length() * 257 + Int(c) * 256 + Int(d)


def test_all_prefixes() raises:
    var base = bind_front(_mix, Tuple[]())
    for i in range(-16, 16):
        var x = String(i)
        var bit = Bool(i % 2)
        var tail = UInt8(i + 17)
        var one = bind_front(_mix, (i,))
        var two = bind_front(_mix, (i, x.copy()))
        var three = bind_front(_mix, (i, x.copy(), bit))
        var complete = bind_front(_mix, (i, x.copy(), bit, tail))
        var args = (i, x.copy()).concat((bit, tail))
        var expected = _mix(i, x, bit, tail)
        assert_equal(base(i, x, bit, tail), expected)
        assert_equal(one(x, bit, tail), expected)
        assert_equal(two(bit, tail), expected)
        assert_equal(unpack(two, (bit, tail)), expected)
        assert_equal(three(tail), expected)
        assert_equal(complete(), expected)
        assert_equal(unpack(_mix, args), expected)


def test_reuse_and_callback() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var events = List[Int]()

    def act(
        a: LifetimeProbe, b: LifetimeProbe, c: LifetimeProbe, suffix: Int
    ) raises {mut events} -> OwnedPointer[Int]:
        events.append(100 * a.id + 10 * b.id + c.id + suffix)
        if suffix < 0:
            raise Error("negative")
        return OwnedPointer(events[len(events) - 1])

    var parts = (LifetimeProbe(1, drops, moves), LifetimeProbe(2, drops, moves))
    var third = LifetimeProbe(0, drops, moves)
    var first = bind_front(act^, parts^)
    assert_equal(len(events), 0)
    var again = first^
    var old = moves[]
    with assert_raises(contains="negative"):
        _ = again(third, -1)
    for i in range(5):
        var result = again(third, i)
        assert_equal(result[], 120 + i)
    assert_equal(moves[], old)
    assert_equal(drops[], [0, 0, 0])
    _ = again^
    assert_equal(events, [119, 120, 121, 122, 123, 124])
    assert_equal(drops[], [0, 1, 1])
    _ = third^
    assert_equal(drops[], [1, 1, 1])


def test_nullary() raises:
    var seen = 0

    def tick() {mut seen}:
        seen += 1

    var run = bind_front(tick, Tuple[]())
    run()
    run()
    assert_equal(seen, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
