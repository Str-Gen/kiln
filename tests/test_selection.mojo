"""Selection by rank and prefix against independent full sorts and partition."""

from std.builtin.sort import partition
from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import SelectionError, nth_element, smallest_k
from datastructures.selection import _order, _select


@fieldwise_init
struct Row(Copyable, Movable):
    var value: Int
    var index: Int


def _rows(data: List[Int]) -> List[Row]:
    var result = List[Row](capacity=len(data))
    for i in range(len(data)):
        result.append(Row(data[i], i))
    return result^


def _permutation(actual: ImmSpan[Row, _], source: List[Row]) raises:
    assert_equal(len(actual), len(source))
    var seen = List[Bool](length=len(source), fill=False)
    for row in actual:
        assert_true(0 <= row.index and row.index < len(source))
        assert_false(seen[row.index])
        seen[row.index] = True
        assert_equal(row.value, source[row.index].value)


def _rank(
    rows: ImmSpan[Row, _],
    source: List[Row],
    expected: List[Row],
    rank: Int,
    less: Some[def(Row, Row) -> Bool],
) raises:
    _permutation(rows, source)
    assert_equal(rows[rank].value, expected[rank].value)
    for i in range(rank):
        assert_false(less(rows[rank], rows[i]))
    for i in range(rank + 1, len(rows)):
        assert_false(less(rows[i], rows[rank]))


def _prefix[
    ordered: Bool
](source: List[Row], expected: List[Row], k: Int, reverse: Bool) raises:
    def less(a: Int, b: Int) {reverse} -> Bool:
        return a > b if reverse else a < b

    var actual = source.copy()
    var mask = 0
    var view = smallest_k[sorted=ordered](
        actual, k, key=lambda row {mask} -> Int: row.value ^ mask, less=less
    )
    assert_equal(len(view), k)
    var keys = List[Int](capacity=k)
    for i in range(k):
        keys.append(view[i].value)
    _permutation(actual, source)
    for i in range(k):
        assert_equal(actual[i].value, keys[i])
    comptime if not ordered:
        sort(keys, less)
    for i in range(k):
        assert_equal(keys[i], expected[i].value)
    if k > 0:
        for i in range(k, len(actual)):
            assert_false(less(actual[i].value, keys[k - 1]))
    if k == 0 or (not ordered and k == len(actual)):
        for i in range(len(actual)):
            assert_equal(actual[i].index, i)


def _check(data: List[Int], reverse: Bool, exhaustive: Bool) raises:
    var source = _rows(data)
    var expected = source.copy()

    def before(a: Row, b: Row) {reverse} -> Bool:
        return a.value > b.value if reverse else a.value < b.value

    sort(expected, before)
    var n = len(data)
    for k in range(n + 1):
        if (
            not exhaustive
            and k > 1
            and k != n // 3
            and k != n // 2
            and k < n - 1
        ):
            continue
        _prefix[False](source, expected, k, reverse)
        _prefix[True](source, expected, k, reverse)
        if k == n:
            continue
        var actual = source.copy()
        nth_element(actual, k, before)
        _rank(actual, source, expected, k, before)
        # Compare the same legal rank on a separate copy. Pinned partition
        # can repeatedly discard only one value on a constant input.
        if n <= 2049:
            var other = source.copy()
            partition(other, k, before)
            _rank(other, source, expected, k, before)


def _permute(mut data: List[Int], pos: Int) raises:
    if pos == len(data):
        _check(data, False, True)
        return
    for i in range(pos, len(data)):
        data.swap_elements(i, pos)
        _permute(data, pos + 1)
        data.swap_elements(i, pos)


def test_all_short_ranks_and_prefixes() raises:
    var data = List[Int]()
    for n in range(7):
        _permute(data, 0)
        data.append(n)
    _check([Int.max, Int.min, 0, 0, Int.min, 7, 7], True, True)
    _check(List[Int](length=37, fill=8), False, True)
    _check([1, 4, 4, 4, 2, 3, 7, 4, 5, 4, 4, 3], True, True)


def _input(n: Int, mode: Int) -> List[Int]:
    var data = List[Int](capacity=n)
    var state = UInt64(20261221)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        match mode:
            case 0:
                data.append(i)
            case 1:
                data.append(n - i)
            case 2:
                data.append(min(i, n - i - 1))
            case 3:
                data.append(i % 13)
            case 4:
                data.append(0)
            case 5:
                # Odd values interleaved with large odds, then the evens.
                if i < n // 2:
                    data.append(i + 1 if i % 2 == 0 else n // 2 + i)
                else:
                    data.append(2 * (i - n // 2 + 1))
            case _:
                data.append(Int(state >> 32) - 2147483648)
    return data^


def test_distributions_and_ties() raises:
    for mode in range(7):
        for n in [15, 16, 17, 24, 25, 26, 63, 64, 65, 257, 2049, 16385]:
            _check(_input(n, mode), n % 3 == 0, False)


def test_public_calls_and_guarded_views() raises:
    var values = [71, 4, 1, 1, 3, 9, 83]
    nth_element(Span(values)[1:6], 2)
    assert_equal(values[3], 3)
    var top = smallest_k[sorted=True](Span(values)[1:6], 3)
    assert_equal(top[0], 1)
    assert_equal(top[1], 1)
    assert_equal(top[2], 3)
    top[0] = 42
    assert_equal(values[1], 42)
    assert_equal(values[0], 71)
    assert_equal(values[6], 83)
    var rows = _rows([1, 2, 3, 4, 3, 2, 1])
    var direction = -1
    nth_element(rows, 2, key=lambda r {direction} -> Int: direction * r.value)
    assert_equal(rows[2].value, 3)
    var first = smallest_k(rows, 1, key=lambda r -> Int: r.value)
    assert_equal(first[0].value, 1)
    var greatest = smallest_k[sorted=True](values, 2, lambda a, b: a > b)
    assert_equal(greatest[0], 83)
    assert_equal(greatest[1], 71)


def test_invalid_arguments_are_atomic() raises:
    var data = List[Int]()
    for n in range(4):
        var original = data.copy()
        for rank in [Int.min, -1, n, n + 1, Int.max]:
            with assert_raises(error=SelectionError.invalid_rank):
                nth_element(data, rank)
            assert_equal(data, original)
        for k in [Int.min, -1, n + 1, Int.max]:
            with assert_raises(error=SelectionError.invalid_count):
                _ = smallest_k[sorted=True](data, k)
            assert_equal(data, original)
        data.append(3 - n)


def test_comparison_bounds_and_forced_fallback() raises:
    for n in [33, 257, 1024, 4099, 16384, 65539]:
        for mode in range(7):
            var data = _input(n, mode)
            var expected = data.copy()
            sort(expected)
            var calls = 0

            def less(a: Int, b: Int) {mut calls} -> Bool:
                calls += 1
                return a < b

            for budget in [0, n, 4 * n]:
                calls = 0
                var actual = data.copy()
                _select(actual, n // 2, less, budget)
                assert_equal(actual[n // 2], expected[n // 2])
                assert_true(calls > 0 and calls <= 64 * n)
                for i in range(n // 2):
                    assert_true(actual[i] <= actual[n // 2])
                for i in range(n // 2 + 1, n):
                    assert_true(actual[i] >= actual[n // 2])
                sort(actual)
                assert_equal(actual, expected)


struct Parcel(Movable):
    var rank: Int
    var index: Int
    var payload: List[String]
    var counters: MutPointer[Int, MutUntrackedOrigin]

    def __init__(
        out self,
        rank: Int,
        index: Int,
        counters: MutPointer[Int, MutUntrackedOrigin],
    ):
        self.rank = rank
        self.index = index
        self.payload = [String(index)]
        self.counters = counters

    def __init__(out self, *, deinit move: Self):
        self.rank = move.rank
        self.index = move.index
        self.payload = move.payload^
        self.counters = move.counters
        self.counters[] += 1

    def __deinit__(deinit self):
        # SAFETY: both counters are live until all Parcels have been dropped.
        self.counters[unsafe_offset=1] += 1


def _owned(
    counters: MutPointer[Int, MutUntrackedOrigin], n: Int, budget: Int
) raises:
    var items = List[Parcel](capacity=n + 2)
    var data = _input(n, 2)
    items.append(Parcel(5, -1, counters))
    for i in range(n):
        items.append(Parcel(data[i], i, counters))
    items.append(Parcel(-1, n, counters))
    counters[] = 0
    var before = 0

    def less(a: Parcel, b: Parcel) {mut before} -> Bool:
        before += 1
        return a.rank < b.rank

    _select(Span(items)[1 : n + 1], n // 2, less, budget)
    assert_true(counters[] > 0 and counters[] <= 128 * n)
    assert_true(before > 0 and before <= 64 * n)
    var sorted_data = data.copy()
    sort(sorted_data)
    assert_equal(items[n // 2 + 1].rank, sorted_data[n // 2])
    var best = smallest_k[sorted=True](Span(items)[1 : n + 1], n // 2, less)
    for i in range(len(best)):
        assert_equal(best[i].rank, sorted_data[i])
    var seen = List[Bool](length=n, fill=False)
    for i in range(1, n + 1):
        var j = items[i].index
        assert_true(0 <= j and j < n)
        assert_false(seen[j])
        seen[j] = True
        assert_equal(items[i].payload[0], String(j))
        assert_equal(items[i].rank, data[j])
    assert_equal(items[0].index, -1)
    assert_equal(items[n + 1].index, n)


def test_move_only_records_and_destruction() raises:
    for n in [33, 257, 4099]:
        for budget in [0, 4 * n]:
            var counters = Array[Int, 2](fill=0)
            # SAFETY: the two counters outlive the whole call.
            _owned(
                counters.unsafe_ptr().unsafe_origin_cast[MutUntrackedOrigin](),
                n,
                budget,
            )
            assert_equal(counters[1], n + 2)


def test_edge_scans_and_prefix_sort_fallback() raises:
    for mode in range(7):
        var source = _input(4099, mode)
        var expected = source.copy()
        sort[stable=True](expected)
        var n = len(source)
        var calls = 0

        def less(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        for rank in [0, 1, n - 2, n - 1]:
            var actual = source.copy()
            calls = 0
            nth_element(actual, rank, less)
            assert_equal(actual[rank], expected[rank])
            assert_equal(
                calls, n - 1 if rank == 0 or rank == n - 1 else 2 * n - 3
            )
        for depth in [0, 1, 2]:
            var actual = source.copy()
            _order(actual, depth, less)
            assert_equal(actual, expected)


def _vector[width: Int](source: List[Int], expected: List[Int]) raises:
    var n = len(source)
    var guarded: List[Int] = [193]
    guarded.extend(Span(source))
    guarded.append(-291)
    var values = Span(guarded)[1 : n + 1]
    if n == 0:
        with assert_raises(error=SelectionError.invalid_rank):
            nth_element[width=width](values, 0)
    else:
        for rank in [0, n // 3, n // 2, n - 1]:
            nth_element[width=width](values, rank)
            assert_equal(values[rank], expected[rank])
            for i in range(rank):
                assert_true(values[i] <= values[rank])
            for i in range(rank + 1, n):
                assert_true(values[i] >= values[rank])
    var view = smallest_k[sorted=True, width=width](values, n // 2)
    for i in range(len(view)):
        assert_equal(view[i], expected[i])
    sort[stable=True](values)
    for i in range(n):
        assert_equal(values[i], expected[i])
    assert_equal(guarded[0], 193)
    assert_equal(guarded[n + 1], -291)


def _widths(n: Int, mode: Int) raises:
    var data = _input(n, mode)
    if n > 1 and mode == 6:
        data[0] = Int.max
        data[n - 1] = Int.min
    var expected = data.copy()
    sort[stable=True](expected)
    _vector[1](data, expected)
    _vector[2](data, expected)
    _vector[4](data, expected)
    _vector[8](data, expected)
    _vector[simd_width_of[Int]()](data, expected)


def test_integer_widths_tails_and_subspans() raises:
    for mode in range(7):
        for n in range(54):
            _widths(n, mode)
        for n in [127, 128, 129, 257, 4099, 65539]:
            _widths(n, mode)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
