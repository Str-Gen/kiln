"""Random hits and gaps in sorted tables ranging from 136 bytes to 32 MiB."""

from std.benchmark import black_box
from std.collections import ImmSpan
from std.testing import assert_equal
from datastructures import lower_bound, upper_bound, equal_range
from timing import header, measure


@inline(.never)
def _run[mode: Int](data: ImmSpan[Int, _], q: Int) -> Int:
    comptime match mode:
        case 0:
            return lower_bound(data, q)
        case 1:
            return upper_bound(data, q)
        case 2:
            var (lo, hi) = equal_range(data, q)
            return lo + hi
        case 3:
            var i = lower_bound(data, q)
            return Int(i < len(data) and data[i] == q)
        case 5:
            # Scalar baseline before checking the adjacent element.
            var lo = lower_bound(data, q)
            if lo == len(data) or q < data[lo]:
                return lo + lo
            return lo + (lo + 1 + upper_bound(data[lo + 1 :], q))
        case _:

            def compare(x: Int) {q} -> Int:
                return Int(x > q) - Int(x < q)

            return Int(Bool(data.binary_search_by(compare)))


def _bench[
    mode: Int
](
    data: ImmSpan[Int, _],
    queries: ImmSpan[Int, _],
    label: StringSpan,
    name: StringSpan,
    run_length: Int,
) raises:
    for q in queries:
        var lo = min(len(data), ((q + 1) // 2) * run_length)
        var hi = min(len(data), (q // 2 + 1) * run_length)
        var expected: Int
        comptime if mode == 0:
            expected = lo
        elif mode == 1:
            expected = hi
        elif mode == 2 or mode == 5:
            expected = lo + hi
        else:
            expected = Int(hi > lo)
        comptime if mode == 2:
            var (first, last) = equal_range(data, q)
            assert_equal(first, lo)
            assert_equal(last, hi)
        assert_equal(_run[mode](data, q), expected)

    def run(i: Int) {data, queries} -> Int:
        return _run[mode](data, black_box(queries[i]))

    measure(label, len(data), name, len(queries), run)


def main() raises:
    header()
    for n in [17, 1024, 65536, 4194304]:
        for case_id in range(4):
            var misses = case_id == 1
            var run_length = [1, 1, 8, n // 2 + 1][case_id]
            var data = List[Int](capacity=n)
            for i in range(n):
                data.append(2 * (i // run_length))
            var state = UInt64(20261221)
            var queries = List[Int](capacity=32768)
            for _ in range(32768):
                state = state * 6364136223846793005 + 1442695040888963407
                queries.append(
                    2 * ((Int(state >> 32) % n) // run_length) + Int(misses)
                )
            var label = ["hit", "miss", "run8", "long"][case_id]
            _bench[0](data, queries, label, "lower", run_length)
            _bench[1](data, queries, label, "upper", run_length)
            _bench[2](data, queries, label, "range", run_length)
            _bench[5](data, queries, label, "two-search", run_length)
            _bench[3](data, queries, label, "contains", run_length)
            _bench[4](data, queries, label, "stdlib", run_length)
