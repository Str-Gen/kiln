"""Independent partition and path models on small exhaustive domains."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.math import inf, nan
from datastructures import (
    AdjacencyListGraph,
    breadth_first_search,
    minimum_jump_path,
    longest_palindromic_substring,
    palindrome_partition,
    squared_error_partition,
    ErrorPartition,
    PartitionError,
)


def _digits(n: Int, var code: Int, base: Int) -> List[Int]:
    var out_data = List[Int]()
    for _ in range(n):
        out_data.append(code % base - 1)
        code //= base
    return out_data^


def _scaled_error(x: ImmSpan[Int, _]) -> Int:
    # 420 is divisible by all lengths through seven.
    var total = 0
    for v in x:
        total += v
    var squares = 0
    for v in x:
        var d = len(x) * v - total
        squares += d * d
    return 420 * squares // (len(x) * len(x))


def _partition_model(x: List[Int]) -> List[Int]:
    var best = List[Int](length=len(x) + 1, fill=Int.max)
    for mask in range(1 << (len(x) - 1)):
        var cost = 0
        var count = 0
        var start = 0
        for i in range(len(x)):
            if i + 1 == len(x) or (mask >> i) & 1:
                cost += _scaled_error(x[start : i + 1])
                count += 1
                start = i + 1
        best[count] = min(best[count], cost)
    return best^


def _check_fit(x: List[Int], p: ErrorPartition, k: Int, best: Int) raises:
    assert_equal(len(p.ends), k)
    var start = 0
    var cost = 0
    for stop in p.ends:
        assert_true(start < stop and stop <= len(x))
        cost += _scaled_error(x[start:stop])
        start = stop
    assert_equal(start, len(x))
    assert_equal(cost, best)
    assert_true(abs(p.error - Float64(best) / 420) <= 2e-14)


def test_piecewise_constants() raises:
    var count = 1
    for n in range(1, 8):
        count *= 3
        for code in range(count):
            var x = _digits(n, code, 3)
            var values = List[Float64]()
            for value in x:
                values.append(Float64(value))
            var best = _partition_model(x)
            for k in range(1, n + 1):
                _check_fit(x, squared_error_partition(values, k), k, best[k])


def test_piecewise_limits_and_ties() raises:
    var values = List[Float64]()
    var empty = squared_error_partition(values, 0)
    assert_equal(len(empty.ends), 0)
    assert_equal(empty.error, Float64(0))
    with assert_raises(error=PartitionError.invalid_count()):
        _ = squared_error_partition(values, 1)
    values.append(0)
    for k in [-1, 0, 2, Int.max]:
        with assert_raises(error=PartitionError.invalid_count()):
            _ = squared_error_partition(values, k)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        values[0] = bad
        with assert_raises(error=PartitionError.nonfinite_value(0)):
            _ = squared_error_partition(values, 1)
    var x: List[Int] = [-1, 0, 1, -1, -1, 0, 1]
    var shifted = List[Float64]()
    for v in x:
        shifted.append(Float64(1 << 50) + Float64(v))
    var best = _partition_model(x)
    for k in range(1, 8):
        _check_fit(x, squared_error_partition(shifted, k), k, best[k])
    var huge: List[Float64] = [1e300, 1e300, -1e300, -1e300]
    var plan = squared_error_partition(huge, 2)
    var expected: List[Int] = [2, 4]
    assert_equal(plan.ends, expected)
    assert_equal(plan.error, Float64(0))
    with assert_raises(error=PartitionError.cost_overflow()):
        _ = squared_error_partition(huge, 1)
    var tiny: List[Float64] = [0, 0, 1e-300]
    var exact = squared_error_partition(tiny, 2)
    assert_equal(exact.ends[0], 2)
    assert_equal(exact.error, Float64(0))
    var flat = List[Float64](length=17, fill=3)
    var ties = squared_error_partition(flat, 4)
    flat.clear()
    var cuts: List[Int] = [1, 2, 3, 17]
    assert_equal(ties.ends, cuts)
    var many = List[Float64](length=65539, fill=7)
    assert_equal(len(squared_error_partition(many, len(many)).ends), len(many))


def _mirror(x: ImmSpan[Int, _]) -> Bool:
    for i in range(len(x) // 2):
        if x[i] != x[len(x) - 1 - i]:
            return False
    return True


def _brute_parts(x: List[Int]) -> Int:
    if not len(x):
        return 0
    var best = len(x)
    for mask in range(1 << (len(x) - 1)):
        var start = 0
        var count = 0
        for i in range(len(x)):
            if (mask >> i) & 1 or i + 1 == len(x):
                if not _mirror(x[start : i + 1]):
                    break
                start = i + 1
                count += 1
        if start == len(x):
            best = min(best, count)
    return best


def test_palindrome_cuts_exhaustive() raises:
    for n in range(12):
        for code in range(1 << n):
            var x = _digits(n, code, 2)
            var cuts = palindrome_partition(x)
            assert_equal(len(cuts), _brute_parts(x))
            var start = 0
            for stop in cuts:
                assert_true(start < stop and stop <= n)
                assert_true(_mirror(x[start:stop]))
                start = stop
            assert_equal(start, n)


def _table_cuts(x: List[Int]) -> List[Int]:
    # Quadratic plan over every palindromic slice, earliest last cut.
    var n = len(x)
    var mirrored = List[Bool](length=n + 1, fill=True)
    var counts = List[Int](length=n + 1, fill=0)
    var cuts = List[Int](length=n + 1, fill=0)
    for end in range(n):
        counts[end + 1] = n + 1
        for start in range(end + 1):
            mirrored[start] = x[start] == x[end] and (
                end - start < 2 or mirrored[start + 1]
            )
            if mirrored[start] and counts[start] + 1 < counts[end + 1]:
                counts[end + 1] = counts[start] + 1
                cuts[end + 1] = start
    var ends = List[Int]()
    var stop = n
    while stop:
        ends.append(stop)
        stop = cuts[stop]
    ends.reverse()
    return ends^


def test_palindrome_plan_matches_table() raises:
    var count = 1
    for n in range(9):
        for code in range(count):
            var x = _digits(n, code, 3)
            assert_equal(palindrome_partition(x), _table_cuts(x))
        count *= 3
    # Periodic and Fibonacci words have many runs of palindromic suffixes.
    var seed = UInt64(7401)
    for n in [64, 377, 610]:
        for kind in range(7):
            var x = List[Int]()
            var phase = 0
            for i in range(n):
                seed = seed * 6364136223846793005 + 1442695040888963407
                if kind < 4:
                    x.append(Int(i % (2 * kind + 2) > kind))
                elif kind == 4:
                    phase += 377
                    x.append(phase // 610)
                    phase %= 610
                elif kind == 5:
                    x.append(Int(seed >> 63))
                else:
                    x.append(Int(i * i % 7 < 4))
            assert_equal(palindrome_partition(x), _table_cuts(x))
            x[n // 2] = 2
            assert_equal(palindrome_partition(x), _table_cuts(x))
            x[n - 1] = 2
            assert_equal(palindrome_partition(x), _table_cuts(x))


def test_palindrome_cuts_ties() raises:
    var words: List[String] = ["a", "b", "a", "b"]
    var expected: List[Int] = [1, 4]
    assert_equal(palindrome_partition(words), expected)
    var flat = List[UInt8](length=1025, fill=255)
    assert_equal(len(palindrome_partition(flat)), 1)
    flat[1024] = 0
    assert_equal(len(palindrome_partition(flat)), 2)
    var distinct = List[Int]()
    for i in range(1025):
        distinct.append(i)
    assert_equal(len(palindrome_partition(distinct)), 1025)


def test_longest_palindrome_all_slices() raises:
    var count = 1
    for n in range(10):
        for code in range(count):
            var x = _digits(n, code, 3)
            var lo = 0
            var length = 0
            for i in range(n):
                for j in range(i + 1, n + 1):
                    if _mirror(x[i:j]) and j - i > length:
                        lo = i
                        length = j - i
            var (first, stop) = longest_palindromic_substring(x)
            assert_equal(first, lo)
            assert_equal(stop, lo + length)
        count *= 3


@fieldwise_init
struct _Symbol(Equatable, Movable):
    var value: Int
    var calls: ArcPointer[Int]

    def __eq__(self, other: Self) -> Bool:
        var count = self.calls.copy()
        count[] += 1
        return self.value == other.value


def test_longest_linear_and_sentinels() raises:
    var raw: List[UInt8] = [3, 0, 35, 255, 255, 35, 0, 2]
    var (first, stop) = longest_palindromic_substring(raw)
    assert_equal(first, 1)
    assert_equal(stop, 7)
    var words: List[String] = ["no", "yes", "no", "ignored"]
    var (a, b) = longest_palindromic_substring(words)
    assert_equal(a, 0)
    assert_equal(b, 3)
    for period in [1, 2, 7]:
        var values = List[_Symbol]()
        var calls = ArcPointer[Int](0)
        for i in range(16384):
            values.append(_Symbol(i % period, calls.copy()))
        var (lo, hi) = longest_palindromic_substring(values)
        assert_equal(lo, 0)
        assert_equal(hi, 16384 if period == 1 else 16383 if period == 2 else 1)
        assert_true(calls[] <= 4 * len(values))


def _jump_graph(data: List[Int]) raises:
    var actual = minimum_jump_path(data)
    if not len(data):
        assert_true(not actual)
        return
    var graph = AdjacencyListGraph(len(data))
    for i in range(len(data)):
        for j in range(i + 1, len(data)):
            if j - i <= data[i]:
                graph.add_edge(i, j)
    var bfs = breadth_first_search(graph, 0)
    var finish = len(data) - 1
    assert_equal(Bool(actual), bfs.distances[finish] >= 0)
    if actual:
        ref path = actual.value()
        assert_equal(len(path), bfs.distances[finish] + 1)
        assert_equal(path[0], 0)
        assert_equal(path[len(path) - 1], finish)
        for i in range(1, len(path)):
            var from_index = path[i - 1]
            assert_true(
                from_index < path[i]
                and path[i] - from_index <= data[from_index]
            )
            assert_equal(bfs.parents[path[i]], from_index)


def test_minimum_jumps_graph() raises:
    var count = 1
    for n in range(9):
        for code in range(count):
            var data = _digits(n, code, 4)
            for i in range(n):
                data[i] += 1
            _jump_graph(data)
        count *= 4


def test_minimum_jumps_extremes() raises:
    var data: List[Int] = [2, Int.max, Int.max, 0, 0, 0]
    _jump_graph(data)
    data[0] = 0
    _jump_graph(data)
    data[0] = Int.max
    _jump_graph(data)
    data[5] = -1
    with assert_raises(error=PartitionError.negative_jump(5)):
        _ = minimum_jump_path(data)
    data[0] = 0
    with assert_raises(error=PartitionError.negative_jump(5)):
        _ = minimum_jump_path(data)
    var ones = List[Int](length=65539, fill=1)
    var all = minimum_jump_path(ones)
    ones.clear()
    assert_equal(len(all.value()), 65539)
    for i in range(len(all.value())):
        assert_equal(all.value()[i], i)
    var wide = List[Int](length=65539, fill=32768)
    var before = wide.copy()
    var path = minimum_jump_path(wide)
    var expected: List[Int] = [0, 2, 32770, 65538]
    assert_equal(path.value(), expected)
    assert_equal(before, wide)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
