"""Check sink state, ordered interleaving, failure and move-only borrows."""

from std.iter import filter
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true

from datastructures import PartitionCounts, consume, consume_if
from lifetime_probe import LifetimeProbe


def test_reuse_sink() raises:
    var sent = List[Int]()
    var hash = UInt64(0)

    def push(item: Int) raises {mut sent, mut hash}:
        sent.append(item)
        hash = hash * 31 + UInt64(item)

    var values: List[Int] = [7, 5, 0, 7, 5, 7]
    assert_equal(consume(values[:0], push), 0)
    assert_equal(consume(values[:3], push), 3)
    var expected: List[Int] = [7, 5, 0]
    for x in filter(values[3:], lambda x: x != 5):
        expected.append(x)
    assert_equal(
        consume_if(values[3:], lambda x: x != 5, push), PartitionCounts(2, 1)
    )
    assert_equal(sent, expected)
    var reference = UInt64(0)
    for item in expected:
        reference = reference * 31 + UInt64(item)
    assert_equal(hash, reference)


def _trace(values: List[Int], fail_at: Int) raises:
    var events = ArcPointer(List[Int]())
    var accepted = 0

    def select(x: Int) {events} -> Bool:
        events[].append(x)
        return x % 2 == 1

    def write(x: Int) raises {events, mut accepted, fail_at}:
        events[].append(-x - 1)
        if accepted == fail_at:
            raise Error("sink full")
        accepted += 1

    var expected = List[Int]()
    var delivered = 0
    var blocked = False
    for x in values:
        expected.append(x)
        if x % 2 == 1:
            expected.append(-x - 1)
            if delivered == fail_at:
                blocked = True
                break
            delivered += 1
    var failed = False
    try:
        var counts = consume_if(values, select, write)
        assert_equal(
            counts, PartitionCounts(delivered, len(values) - delivered)
        )
    except e:
        assert_equal(String(e), "sink full")
        failed = True
    assert_equal(failed, blocked)
    assert_equal(accepted, delivered)
    assert_equal(events[], expected)


def test_every_failure_prefix() raises:
    for n in range(9):
        for mask in range(1 << n):
            var values = List[Int]()
            for i in range(n):
                values.append(2 * i + ((mask >> i) & 1))
            for fail_at in range(n + 1):
                _trace(values, fail_at)


def test_consume_stops_on_error() raises:
    var seen = List[String]()
    var data: List[String] = ["first", "stop", "later"]

    def visit(s: String) raises {mut seen}:
        seen.append(s.copy())
        if s == "stop":
            raise Error("stop")

    var failed = False
    try:
        _ = consume(data, visit)
    except e:
        assert_equal(String(e), "stop")
        failed = True
    assert_true(failed)
    assert_equal(seen, ["first", "stop"])


def test_borrow_move_only() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var seen = List[Int]()

    def visit(item: LifetimeProbe) raises {mut seen}:
        seen.append(item.id)

    var data = List[LifetimeProbe]()
    for i in range(3):
        data.append(LifetimeProbe(i, drops, moves))
    var before = moves[]
    assert_equal(consume(data, visit), 3)
    assert_equal(
        consume_if(data, lambda x: x.id != 1, visit), PartitionCounts(2, 1)
    )
    assert_equal(seen, [0, 1, 2, 0, 2])
    assert_equal(moves[], before)
    assert_equal(drops[], [0, 0, 0])
    data.clear()
    assert_equal(drops[], [1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
