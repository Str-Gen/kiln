"""Exact stability, permutation, projection costs and ownership."""

from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_false
from datastructures import integer_sort


@fieldwise_init
struct Row(Copyable, Movable):
    var key: UInt32
    var index: Int


def _check[dtype: DType](data: List[Row]) raises:
    def key(row: Row) -> Scalar[dtype]:
        return bitcast[dtype](row.key)

    def less(a: Row, b: Row) -> Bool:
        return key(a) < key(b)

    var expected = data.copy()
    var unstable = data.copy()
    var actual = data.copy()
    sort[stable=True](expected, less)
    sort(unstable, less)
    integer_sort(actual, key)
    var seen = List[Bool](length=len(data), fill=False)
    for i in range(len(data)):
        assert_equal(actual[i].key, expected[i].key)
        assert_equal(actual[i].index, expected[i].index)
        assert_equal(unstable[i].key, expected[i].key)
        var index = unstable[i].index
        assert_false(seen[index])
        seen[index] = True
        assert_equal(data[index].key, unstable[i].key)

    var numbers = List[Scalar[dtype]](capacity=len(data) + 2)
    numbers.append(41)
    for row in data:
        numbers.append(key(row))
    numbers.append(42)
    integer_sort(Span(numbers)[1 : len(data) + 1])
    for i in range(len(data)):
        assert_equal(numbers[i + 1], key(expected[i]))
    assert_equal(numbers[0], 41)
    assert_equal(numbers[len(data) + 1], 42)


def test_distributions_and_extrema() raises:
    for n in [0, 1, 2, 7, 15, 16, 17, 31, 32, 33, 255, 256, 257, 4099]:
        var rows = List[Row](capacity=n)
        for distribution in range(8):
            rows.clear()
            var state = UInt64(20261221)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var key = UInt32(state >> 32)
                match distribution:
                    case 0:
                        key = UInt32(i)
                    case 1:
                        key = UInt32(n - i)
                    case 2:
                        key = 123
                    case 3:
                        key %= 5
                    case 4:
                        key = UInt32(i ^ 1)
                    case 5:
                        if i % 23:
                            key = 0
                    case 6:
                        var extremes: Array[UInt32, 6] = [
                            0,
                            0x7FFFFFFF,
                            0x80000000,
                            0xFFFFFFFF,
                            1,
                            0x80000001,
                        ]
                        key = extremes[i % 6]
                    case _:
                        pass
                rows.append(Row(key, i))
            _check[.uint32](rows)
            _check[.int32](rows)


@fieldwise_init
struct Ticket(Copyable, Movable):
    var rank: Int32
    var description: String


def test_captured_projection_and_subspan() raises:
    for n in [0, 1, 7, 37, 513]:
        var rows: List[Ticket] = [Ticket(0, "left")]
        for i in range(n):
            rows.append(Ticket(Int32(i % 7), String(i)))
        rows.append(Ticket(1, "right"))
        var sign = Int32(-1)
        var calls = 0

        def project(ticket: Ticket) {mut calls, sign} -> Int32:
            calls += 1
            return sign * ticket.rank

        var expected = rows.copy()
        sort[stable=True](
            Span(expected)[1 : n + 1],
            lambda a, b {sign}: sign * a.rank < sign * b.rank,
        )
        integer_sort(Span(rows)[1 : n + 1], project)
        assert_equal(calls, n if n > 1 else 0)
        for i in range(n + 2):
            assert_equal(rows[i].rank, expected[i].rank)
            assert_equal(rows[i].description, expected[i].description)


struct Parcel(Movable):
    var index: Int
    var contents: List[String]
    var counters: MutPointer[Int, MutUntrackedOrigin]

    def __init__(
        out self, index: Int, counters: MutPointer[Int, MutUntrackedOrigin]
    ):
        self.index = index
        self.contents = [String(index)]
        self.counters = counters

    def __init__(out self, *, deinit move: Self):
        self.index = move.index
        self.contents = move.contents^
        self.counters = move.counters
        self.counters[] += 1

    def __deinit__(deinit self):
        # SAFETY: counters points at two live Int slots throughout the test.
        self.counters[unsafe_offset=1] += 1


def _move_only(counters: MutPointer[Int, MutUntrackedOrigin], n: Int) raises:
    var items = List[Parcel](capacity=n)
    for i in range(n):
        items.append(Parcel(i, counters))
    counters[] = 0
    integer_sort(items, lambda parcel -> UInt32: UInt32(parcel.index % 5))
    # Exactly four passes, each moving every live record once.
    if n == 1025:
        assert_equal(counters[], 4 * n)
    var pos = 0
    for rank in range(5):
        for i in range(rank, n, 5):
            assert_equal(items[pos].index, i)
            assert_equal(items[pos].contents[0], String(i))
            pos += 1


def test_moves_and_destruction() raises:
    for n in [17, 1025]:
        var counters = Array[Int, 2](fill=0)
        # SAFETY: counters outlives every parcel, including on test failure.
        _move_only(
            counters.unsafe_ptr().unsafe_origin_cast[MutUntrackedOrigin](), n
        )
        assert_equal(counters[1], n)


def _primitive[
    dtype: DType, //, width: Int, workers: Int
](data: List[Scalar[dtype]], expected: List[Scalar[dtype]]) raises:
    var guarded = data.copy()
    integer_sort[width=width, workers=workers](Span(guarded)[1 : len(data) - 1])
    assert_equal(guarded, expected)


def _check_primitive[dtype: DType](n: Int, few: Bool) raises:
    var state = UInt64(20261221)
    var data = List[Scalar[dtype]](capacity=n + 2)
    data.append(42)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = UInt32(state >> 32)
        if few:
            k &= 0x80000007
        data.append(bitcast[dtype](k))
    data.append(23)
    var expected = data.copy()
    sort(Span(expected)[1 : n + 1])
    _primitive[1, 1](data, expected)
    _primitive[2, 1](data, expected)
    _primitive[4, 1](data, expected)
    comptime width = simd_width_of[Scalar[dtype]]()
    _primitive[width, 1](data, expected)
    _primitive[1, 2](data, expected)
    _primitive[1, 4](data, expected)
    _primitive[width, 4](data, expected)


def test_primitive_tails_and_worker_budgets() raises:
    for n in [0, 1, 2, 17, 31, 32, 33, 47, 48, 49, 257, 524303]:
        _check_primitive[.uint32](n, False)
        _check_primitive[.int32](n, True)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
