"""Independent models for borrowed range operations."""

from std.memory import ArcPointer
from std.sys import simd_width_of
from datastructures.range_operations import _rotate
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    RangeError,
    next_permutation,
    prev_permutation,
    rotate,
)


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


def _enumerate_arrangements(
    mut counts: List[Int],
    mut prefix: List[Int],
    remaining: Int,
    mut rows: List[List[Int]],
):
    if remaining == 0:
        var row = prefix.copy()
        row.append(Int.max)
        rows.append(row^)
        return
    for symbol in range(len(counts)):
        if counts[symbol]:
            counts[symbol] -= 1
            prefix.append(symbol)
            _enumerate_arrangements(counts, prefix, remaining - 1, rows)
            _ = prefix.pop()
            counts[symbol] += 1


def _descending(a: Int, b: Int) -> Bool:
    return a > b


def test_permutations_all_ordered_multisets() raises:
    var total = 0
    for n in range(8):
        # A bit for each gap separates consecutive distinct symbols.
        for mask in range(1 << max(n - 1, 0)):
            var counts = List[Int]()
            for i in range(n):
                if i == 0 or mask & (1 << (i - 1)):
                    counts.append(0)
                counts[len(counts) - 1] += 1
            var rows = List[List[Int]]()
            var prefix: List[Int] = [Int.min]
            _enumerate_arrangements(counts, prefix, n, rows)
            total += len(rows)
            for i in range(len(rows)):
                var successor = (i + 1) % len(rows)
                var predecessor = (i + len(rows) - 1) % len(rows)
                var a = rows[i].copy()
                assert_equal(
                    next_permutation(Span(a)[1 : n + 1]), successor != 0
                )
                assert_equal(a, rows[successor])
                a = rows[i].copy()
                assert_equal(prev_permutation(Span(a)[1 : n + 1]), i != 0)
                assert_equal(a, rows[predecessor])
                a = rows[i].copy()
                assert_equal(
                    next_permutation(Span(a)[1 : n + 1], _descending), i != 0
                )
                assert_equal(a, rows[predecessor])
                a = rows[i].copy()
                assert_equal(
                    prev_permutation(Span(a)[1 : n + 1], _descending),
                    successor != 0,
                )
                assert_equal(a, rows[successor])
    assert_equal(total, 52610)


def _ticket_group(a: Ticket, b: Ticket) -> Bool:
    return a.position // 2 < b.position // 2


def _step_tickets(drops: ArcPointer[List[Int]]) raises:
    var tickets = List[Ticket]()
    for i in [0, 3, 2, 1]:
        tickets.append(Ticket(i, String(i), drops.copy()))
    assert_equal(next_permutation(tickets, _ticket_group), True)
    var groups: List[Int] = []
    for j in range(len(tickets)):
        ref item = tickets[j]
        groups.append(item.position // 2)
        assert_equal(item.payload, String(item.position))
    assert_equal(groups, [1, 0, 0, 1])
    assert_equal(prev_permutation(tickets, _ticket_group), True)
    for i in range(4):
        assert_equal(tickets[i].position // 2, Int(i == 1 or i == 2))
        assert_equal(drops[][i], 0)


def test_permutations_move_only_equivalent_keys() raises:
    var drops = ArcPointer[List[Int]](List[Int](length=4, fill=0))
    _step_tickets(drops)
    assert_equal(drops[], [1, 1, 1, 1])


def test_permutations_comparison_bound() raises:
    for n in [2, 3, 5, 64, 4099]:
        var calls = 0

        def before(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        var numbers: List[Int] = [n - 2, n - 1]
        for i in range(n - 2):
            numbers.append(n - 3 - i)
        assert_equal(next_permutation(numbers, before), True)
        assert_equal(calls, 2 * n - 3)
        assert_equal(numbers[0], n - 1)
        for i in range(1, n):
            assert_equal(numbers[i], i - 1)
        calls = 0
        assert_equal(prev_permutation(numbers, before), True)
        assert_equal(calls, n - 1 if n == 2 else n)
        calls = 0
        numbers = List[Int](length=n, fill=7)
        assert_equal(next_permutation(numbers, before), False)
        assert_equal(calls, n - 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
