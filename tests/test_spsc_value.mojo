# Test-only scheduling follows the pinned Mojo 1.3 runtime tests.
# Both sides are bounded so even a serial worker pool can finish.
from std.runtime._asyncrt import create_task
from datastructures import LatestWriter
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from std.memory import ArcPointer
from datastructures import spsc_value
from lifetime_probe import LifetimeProbe


def test_latest_only_and_wraparound() raises:
    var tx, rx = spsc_value[Int]()
    assert_false(Bool(rx.take()))
    var last = Optional[Int]()
    var s = UInt64(20261227)
    for i in range(20003):
        s = s * 6364136223846793005 + 1442695040888963407
        if s >> 62:
            tx.publish(i)
            last = i
        else:
            var got = rx.take()
            assert_equal(Bool(got), Bool(last))
            if got:
                assert_equal(got.value(), last.take())


def _check(d: ArcPointer[List[Int]], moves: ArcPointer[Int]) raises:
    var tx, rx = spsc_value[LifetimeProbe]()
    tx.publish(LifetimeProbe(0, d, moves))
    tx.publish(LifetimeProbe(1, d, moves))
    assert_equal(d[][0], 1)
    var one = rx.take()
    assert_equal(one.value().id, 1)
    tx.publish(LifetimeProbe(2, d, moves))
    _ = tx^
    assert_equal(rx.take().value().id, 2)
    assert_false(Bool(rx.take()))


def test_payload_cleanup() raises:
    var d = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    _check(d, moves)
    for count in d[]:
        assert_equal(count, 1)


@fieldwise_init
struct Snapshot(Movable):
    var id: Int
    var inverse: Int
    var word: Int
    var square: Int


def test_monotone_untorn_snapshots() raises:
    __async def publish(mut writer: LatestWriter[Snapshot]) -> Int:
        for i in range(1, 50004):
            writer.publish(Snapshot(i, ~i, i * 37, i * i))
        return 50003

    var tx, rx = spsc_value[Snapshot]()
    var job = create_task(publish(tx))
    var last = 0
    var ok = True
    for _ in range(50003):
        var next = rx.take()
        if next:
            var x = next.take()
            ok = (
                ok
                and x.id > last
                and x.inverse == ~x.id
                and x.word == x.id * 37
                and x.square == x.id * x.id
            )
            last = x.id
    var end = job.wait()
    var tail = rx.take()
    if tail:
        assert_true(tail.value().id > last)
        last = tail.value().id
    assert_true(ok)
    assert_equal(last, end)
    assert_false(Bool(rx.take()))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
