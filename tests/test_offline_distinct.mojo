from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import offline_distinct

comptime Window = Tuple[Int, Int]
comptime Moves = SIMD[DType.uint128, 1]


def _check(values: List[Int], requests: List[Window]) raises:
    var original = values.copy()
    var order = requests.copy()
    var result = offline_distinct(values, requests)
    assert_equal(len(result.counts), len(requests))
    for j in range(len(requests)):
        var a, b = requests[j]
        var seen = Set[Int]()
        for i in range(a, b):
            seen.add(values[i])
        assert_equal(result.counts[j], len(seen))
    assert_true(result.removals <= result.insertions)
    assert_true(result.insertions - result.removals <= Moves(len(values)))
    assert_equal(values, original)
    assert_equal(requests, order)


def test_all_windows_over_short_arrays() raises:
    var limit = 1
    for n in range(8):
        var requests = List[Window]()
        for r in range(n, -1, -1):
            for l in range(r + 1):
                requests.append((l, r))
        for code in range(limit):
            var x = code
            var data = List[Int]()
            for _ in range(n):
                data.append((x % 3) - 1)
                x //= 3
            _check(data, requests)
        limit *= 3
    _check(
        [Int.min, 0, Int.max, Int.min, Int.max],
        [(0, 5), (1, 3), (1, 3), (0, 0), (2, 5)],
    )


def test_exact_endpoint_moves_including_disjoint_windows() raises:
    # Block length 4. Enumerate the expected itinerary independently.
    var values = List[Int](length=16, fill_with=lambda i: i % 5)
    var requests: List[Window] = [
        (15, 16),
        (5, 6),
        (4, 15),
        (9, 14),
        (0, 3),
        (4, 4),
        (1, 8),
        (2, 8),
        (2, 8),
        (12, 13),
        (6, 12),
        (8, 9),
    ]
    _check(values, requests)
    var result = offline_distinct(values, requests)
    var itinerary: List[Window] = [
        (0, 3),
        (1, 8),
        (2, 8),
        (2, 8),
        (4, 15),
        (6, 12),
        (5, 6),
        (8, 9),
        (9, 14),
        (15, 16),
        (12, 13),
    ]
    var adds = 0
    var removes = 0
    var l = 0
    var r = 0
    for a, b in itinerary:
        adds += max(0, l - a) + max(0, b - r)
        removes += max(0, a - l) + max(0, r - b)
        l = a
        r = b
    assert_equal(result.insertions, Moves(adds))
    assert_equal(result.removals, Moves(removes))
    requests.reverse()
    var back = offline_distinct(values, requests)
    result.counts.reverse()
    assert_equal(back.counts, result.counts)
    assert_equal(back.insertions, result.insertions)
    assert_equal(back.removals, result.removals)


def test_strings_empty_bounds_and_snapshots() raises:
    var names: List[String] = ["", "book", "b", "book", "book", "book", ""]
    var requests: List[Window] = [
        (0, 0),
        (0, 4),
        (1, 6),
        (3, 6),
        (5, 7),
        (0, 7),
        (7, 7),
    ]
    var result = offline_distinct(names, requests)
    var copy = result.copy()
    result.counts.clear()
    names.clear()
    requests.clear()
    assert_equal(copy.counts, [0, 3, 2, 1, 2, 3, 0])
    var none = offline_distinct(names, requests)
    assert_equal(len(none.counts), 0)
    assert_equal(none.insertions, Moves(0))
    assert_equal(none.removals, Moves(0))
    _check([], [(0, 0), (0, 0)])
    for bad in [Int.min, -1, 4, Int.max]:
        with assert_raises():
            _ = offline_distinct([1, 2, 3], [(0, 3), (bad, bad)])
        with assert_raises():
            _ = offline_distinct([1, 2, 3], [(0, 3), (0, bad)])
    with assert_raises():
        _ = offline_distinct([1, 2, 3], [(0, 2), (2, 1)])
    with assert_raises():
        _ = offline_distinct(names, [(0, 1)])


def test_ordering_extremes_and_random_batches() raises:
    var n = 4097
    var same = List[Int](length=n, fill=42)
    var windows = List[Window]()
    for _ in range(n):
        windows.append((0, n))
        windows.append((0, 1))
        windows.append((n, n))
    var result = offline_distinct(same, windows)
    assert_equal(result.insertions, Moves(n))
    assert_equal(result.removals, Moves(0))
    for i in range(len(windows)):
        assert_equal(result.counts[i], Int(i % 3 != 2))

    var seed = UInt64(7201)
    for count in [1, 15, 16, 17, 63, 64, 65, 257, 1025]:
        var data = List[Int]()
        var queries = List[Window]()
        for _ in range(count):
            seed = seed * 6364136223846793005 + 1442695040888963407
            data.append(Int(seed >> 32) % (count // 4 + 1))
        for _ in range(1024):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var l = Int(seed >> 32) % (count + 1)
            var r = Int(seed & 0xFFFFFFFF) % (count + 1)
            queries.append((min(l, r), max(l, r)))
        _check(data, queries)
        for i in range(count):
            data[i] = i
        _check(data, queries)


def test_long_periodic_input_by_formula() raises:
    # A window of a period-p sequence holds min(p, length) values. Nested,
    # sliding and shared-end windows over many repeats.
    var n = 60000
    for period in [1, 2, 977, 60000]:
        var data = List[Int](capacity=n)
        for i in range(n):
            data.append(-(i % period))
        var queries = List[Window]()
        for i in range(0, n, 3):
            queries.append((i // 2, n - i // 2))
            queries.append((i, min(n, i + 977)))
            queries.append((i, n))
        var result = offline_distinct(data, queries)
        for i in range(len(queries)):
            var a, b = queries[i]
            assert_equal(result.counts[i], min(period, b - a))


@fieldwise_init
struct _Entry(Comparable, Movable):
    var number: Int

    def __lt__(self, other: Self) -> Bool:
        return self.number // 10 < other.number // 10

    def __eq__(self, other: Self) -> Bool:
        return self.number == other.number


def test_move_only_order_equivalence() raises:
    var items = List[_Entry]()
    for x in [10, 11, 20, 19, 29, 30, 31, 11]:
        items.append(_Entry(x))
    var result = offline_distinct(
        items, [(0, 8), (0, 2), (4, 7), (2, 5), (3, 3)]
    )
    assert_equal(result.counts, [3, 1, 2, 2, 0])
    assert_equal(items[3].number, 19)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
