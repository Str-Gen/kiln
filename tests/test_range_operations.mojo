"""Independent models for borrowed range operations."""

from std.memory import ArcPointer
from std.sys import simd_width_of
from datastructures.range_operations import _rotate
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import RangeError, rotate


def test_rotate_all_pivots_and_guards() raises:
    var state = UInt64(20261222)
    for n in range(258):
        var original: List[Int] = [Int.min]
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            original.append(Int(state >> 56))
        original.append(Int.max)
        for pivot in range(n + 1):
            var actual = original.copy()
            var expected: List[Int] = [Int.min]
            expected.extend(Span(original)[1 + pivot : n + 1])
            expected.extend(Span(original)[1 : 1 + pivot])
            expected.append(Int.max)
            rotate(Span(actual)[1 : n + 1], pivot)
            assert_equal(actual, expected)
            var scalar = original.copy()
            _rotate[False](Span(scalar)[1 : n + 1], pivot)
            assert_equal(actual, scalar)
            rotate(Span(actual)[1 : n + 1], n - pivot)
            assert_equal(actual, original)
        for bad in [Int.min, -1, n + 1, Int.max]:
            var actual = original.copy()
            with assert_raises(error=RangeError.invalid_pivot):
                rotate(Span(actual)[1 : n + 1], bad)
            assert_equal(actual, original)


def test_rotate_alignment_and_long_tails() raises:
    comptime width = simd_width_of[Int]()
    for pad in range(width):
        for n in [16 * width - 1, 16 * width, 16 * width + 1, 4099]:
            var source = List[Int]()
            for i in range(n + pad + 1):
                source.append(i)
            for p in [0, 1, width - 1, n // 2, n - 1, n]:
                var actual = source.copy()
                rotate(Span(actual)[pad : pad + n], p)
                for i in range(len(actual)):
                    var index = (
                        pad + (i - pad + p) % n if pad <= i
                        and i < pad + n else i
                    )
                    assert_equal(actual[i], source[index])


@fieldwise_init
struct Ticket(Movable):
    var position: Int
    var payload: String
    var drops: ArcPointer[List[Int]]

    def __deinit__(deinit self):
        self.drops[][self.position] += 1


def _rotate_tickets(n: Int, pivot: Int, drops: ArcPointer[List[Int]]) raises:
    var tickets = List[Ticket]()
    for i in range(n):
        tickets.append(Ticket(i, String("ticket-", i), drops.copy()))
    rotate(tickets, pivot)
    for i in range(n):
        var expected = (i + pivot) % n
        assert_equal(tickets[i].position, expected)
        assert_equal(tickets[i].payload, String("ticket-", expected))
        assert_equal(drops[][i], 0)


def test_rotate_move_only_lifetime() raises:
    for n in range(17):
        for pivot in range(n + 1):
            var drops = ArcPointer[List[Int]](List[Int](length=n, fill=0))
            _rotate_tickets(n, pivot, drops)
            assert_equal(drops[], List[Int](length=n, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
