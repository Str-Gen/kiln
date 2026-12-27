# Test-only scheduling follows the pinned Mojo 1.3 runtime tests.
# Both sides are bounded so even a serial worker pool can finish.
from std.runtime._asyncrt import create_task
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import BoundedCounter, HandoffError


def test_limits_and_shared_handles() raises:
    with assert_raises(error=HandoffError.invalid_initial):
        _ = BoundedCounter(5, initial=6)
    var b = BoundedCounter(0)
    assert_equal(b.try_reserve(0).value(), UInt64(0))
    assert_false(Bool(b.try_reserve()))
    assert_true(b.release(0))
    var a = BoundedCounter(UInt64.max, initial=UInt64.max - 3)
    var peer = a.copy()
    assert_equal(a.try_reserve(2).value(), UInt64.max - 3)
    assert_false(Bool(peer.try_reserve(2)))
    assert_equal(peer.fetch_add_saturating(UInt64.max), UInt64.max - 1)
    assert_equal(a.load(), UInt64.max)
    assert_true(peer.release(UInt64.max))
    assert_equal(a.load(), UInt64(0))
    assert_false(a.release())


def test_independent_unsigned_model() raises:
    var s = UInt64(12345)
    var a = BoundedCounter(137)
    var n = 0
    for _ in range(10001):
        s = s * 6364136223846793005 + 1442695040888963407
        var k = Int((s >> 25) % 67)
        if s >> 62 == 0:
            var got = a.try_reserve(UInt64(k))
            assert_equal(Bool(got), n + k <= 137)
            if got:
                assert_equal(got.value(), UInt64(n))
                n += k
        elif s >> 62 == 1:
            assert_equal(a.fetch_add_saturating(UInt64(k)), UInt64(n))
            n = min(137, n + k)
        else:
            assert_equal(a.release(UInt64(k)), n >= k)
            if n >= k:
                n -= k
        assert_equal(a.load(), UInt64(n))


def test_unique_reservations_from_four_workers() raises:
    __async def reserve(
        mut counter: BoundedCounter, mut ids: List[UInt64]
    ) -> Int:
        for _ in range(8192):
            var ticket = counter.try_reserve()
            if ticket:
                ids.append(ticket.value())
        return len(ids)

    var a = BoundedCounter(32768)
    var b = a.copy()
    var c = a.copy()
    var d = a.copy()
    var ids0 = List[UInt64]()
    var ids1 = List[UInt64]()
    var ids2 = List[UInt64]()
    var ids3 = List[UInt64]()
    var task0 = create_task(reserve(a, ids0))
    var task1 = create_task(reserve(b, ids1))
    var task2 = create_task(reserve(c, ids2))
    var task3 = create_task(reserve(d, ids3))
    var total = task0.wait() + task1.wait() + task2.wait() + task3.wait()
    assert_equal(total, 32768)
    var seen = List[Bool](length=32768, fill=False)
    for ids in [ids0^, ids1^, ids2^, ids3^]:
        for ticket in ids:
            assert_true(ticket < 32768)
            assert_false(seen[Int(ticket)])
            seen[Int(ticket)] = True
    assert_equal(a.load(), UInt64(32768))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
