"""Independent models for borrowed range operations."""

from std.collections import ImmSpan
from std.memory import ArcPointer
from std.sys import simd_width_of
from datastructures.range_operations import _rotate
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    RangeError,
    first_mismatch,
    last_mismatch,
    minmax_indices,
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


def _mismatch_model(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) raises:
    var indices = List[Int]()
    var i = 0
    for x, y in zip(a, b):
        if x != y:
            indices.append(i)
        i += 1
    for j in range(i, max(len(a), len(b))):
        indices.append(j)
    var first = first_mismatch(a, b)
    var last = last_mismatch(a, b)
    assert_equal(not first, a == b)
    assert_equal(not last, a == b)
    assert_equal(first.or_else(-1), indices[0] if indices else -1)
    assert_equal(last.or_else(-1), indices[len(indices) - 1] if indices else -1)


def _guarded_bits(n: Int, code: Int, start: Int) -> List[Int]:
    var row = List[Int](length=start, fill=-1)
    for i in range(n):
        row.append((code >> i) & 1)
    row.append(-2)
    return row^


def test_mismatch_all_binary_windows() raises:
    for m in range(7):
        for x in range(1 << m):
            var a = _guarded_bits(m, x, 1)
            for n in range(7):
                for y in range(1 << n):
                    var b = _guarded_bits(n, y, 2)
                    _mismatch_model(Span(a)[1 : 1 + m], Span(b)[2 : 2 + n])
    var shared: List[Int] = [0, 0, 0, 1, 1, 0, 1, 1, 0, 0]
    for i in range(len(shared) + 1):
        for j in range(len(shared) + 1):
            _mismatch_model(Span(shared)[i:], Span(shared)[j:])


def test_mismatch_heterogeneous_short_circuit() raises:
    var sizes: List[Int] = [1, 2, 3, 4, 5]
    var labels: List[String] = ["a", "bb", "c", "dddd", "eeeee"]
    var calls = 0

    def matches(size: Int, name: String) {mut calls} -> Bool:
        calls += 1
        return name.byte_length() == size

    assert_equal(first_mismatch(sizes, labels, matches).value(), 2)
    assert_equal(calls, 3)
    calls = 0
    assert_equal(last_mismatch(sizes, labels, matches).value(), 2)
    assert_equal(calls, 3)
    calls = 0
    assert_equal(last_mismatch(Span(sizes)[:1], labels, matches).value(), 4)
    assert_equal(calls, 0)
    assert_equal(first_mismatch(Span(sizes)[:1], labels, matches).value(), 1)
    assert_equal(calls, 1)


def _check_bytes[
    width: Int
](
    left: ImmSpan[UInt8, _], right: ImmSpan[UInt8, _], first: Int, last: Int
) raises:
    assert_equal(first_mismatch[width](left, right).or_else(-1), first)
    assert_equal(last_mismatch[width](left, right).or_else(-1), last)


def test_mismatch_unaligned_bytes_and_tails() raises:
    comptime width = simd_width_of[UInt8]()
    var a = List[UInt8](length=3 * width + 1, fill=127)
    var b = a.copy()
    for pad in range(width):
        var offset = width - 1 - pad
        for n in range(2 * width + 2):
            var x = Span(a)[pad : pad + n]
            var y = Span(b)[offset : offset + n]
            _check_bytes[width](x, y, -1, -1)
            for i in range(n):
                y[i] = 255
                assert_equal(first_mismatch(x, y).value(), i)
                assert_equal(last_mismatch(x, y).value(), i)
                _check_bytes[1](x, y, i, i)
                _check_bytes[4](x, y, i, i)
                _check_bytes[width](x, y, i, i)
                y[i] = 127
            if n:
                _check_bytes[width](x, y[: n - 1], n - 1, n - 1)
                _check_bytes[width](x[: n - 1], y, n - 1, n - 1)
                y[0] = 0
                y[n - 1] = 128
                _check_bytes[width](x, y, 0, n - 1)
                y[0] = 127
                y[n - 1] = 127


def _extrema_model(row: ImmSpan[Int, _], descending: Bool) raises:
    var calls = 0

    def before(a: Int, b: Int) {mut calls, descending} -> Bool:
        calls += 1
        return a > b if descending else a < b

    var n = len(row)
    var actual = minmax_indices(row, before)
    if not descending:
        assert_equal(actual, minmax_indices(row))
    if n == 0:
        assert_equal(Bool(actual), False)
        assert_equal(calls, 0)
        return
    var first = 0
    var last = n - 1
    for i in range(1, n):
        if row[i] > row[first] if descending else row[i] < row[first]:
            first = i
    for j in range(n - 2, -1, -1):
        if row[j] < row[last] if descending else row[j] > row[last]:
            last = j
    var low = row[0]
    var high = row[0]
    for i in range(1, n):
        low = min(low, row[i])
        high = max(high, row[i])
    var (got_first, got_last) = actual.value()
    assert_equal(got_first, first)
    assert_equal(got_last, last)
    assert_equal(row[got_first], high if descending else low)
    assert_equal(row[got_last], low if descending else high)
    assert_equal(calls, 3 * (n - 1) // 2)


def test_minmax_ternary_windows_and_budget() raises:
    var count = 1
    for n in range(10):
        for code in range(count):
            var v = code
            var data: List[Int] = [Int.min]
            for _ in range(n):
                data.append(v % 3 - 1)
                v //= 3
            data.append(Int.max)
            _extrema_model(Span(data)[1 : n + 1], False)
            _extrema_model(Span(data)[1 : n + 1], True)
        count *= 3
    var extremes: List[Int] = [Int.max, Int.min, Int.min, 0, Int.max]
    _extrema_model(extremes, False)
    _extrema_model(extremes, True)
    var long = List[Int](length=65538, fill=17)
    _extrema_model(long, False)
    long[0] = 18
    _extrema_model(Span(long)[:65537], True)


def test_minmax_move_only_projection_ties() raises:
    var drops = ArcPointer[List[Int]](List[Int](length=6, fill=0))
    var tickets = List[Ticket]()
    for i in [3, 5, 0, 4, 1, 2]:
        tickets.append(Ticket(i, String(i), drops.copy()))
    var (first, last) = minmax_indices(tickets, _ticket_group).value()
    assert_equal(first, 2)
    assert_equal(last, 3)
    assert_equal(drops[], List[Int](length=6, fill=0))
    tickets.clear()
    assert_equal(drops[], List[Int](length=6, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
