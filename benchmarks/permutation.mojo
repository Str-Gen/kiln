"""Separate order compilation, checked mutation, reuse and numeric gather."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import Permutation, apply_permutation
from timing import header, report


def _indices(n: Int, mode: Int) -> List[Int]:
    var a = List[Int](capacity=n)
    for i in range(n):
        if mode == 1:
            a.append(n - 1 - i)
        elif mode == 2:
            a.append((i + n // 3 + 1) % n)
        else:
            a.append(i)
    if mode == 3:
        var state = UInt64(20261224)
        for i in range(n - 1, 0, -1):
            state = state * 6364136223846793005 + 1442695040888963407
            var j = Int(state % UInt64(i + 1))
            var x = a[i]
            a[i] = a[j]
            a[j] = x
    return a^


def _sample[
    action: Int, width: Int
](
    data: List[Int],
    indices: ImmSpan[Int, _],
    plan: Permutation,
    mode: Int,
    sample: Int,
) raises:
    var n = len(data)
    var reps = max(2, 32768 // n)
    var checksum = 0
    var begin = perf_counter_ns()
    for _ in range(reps):
        comptime if action == 3:
            var p = Permutation(black_box(indices))
            keep(p)
            checksum += len(p) + p.swap_count()
        else:
            var values: List[Int]
            comptime if action == 2:
                values = plan.gathered[width](black_box(Span(data)))
            else:
                values = data.copy()
                comptime if action == 0:
                    apply_permutation(values, black_box(indices))
                else:
                    plan.apply(values)
            keep(values)
            checksum += values[0] + values[n // 2] + values[n - 1]
    var elapsed = perf_counter_ns() - begin
    report(
        String(action * 10 + mode),
        n,
        String(width),
        sample,
        reps,
        elapsed,
        checksum,
    )


def main() raises:
    header()
    for n in [7, 33, 257, 4099, 65539]:
        var data = List[Int](capacity=n)
        for i in range(n):
            data.append(71 * i + 3)
        for mode in range(4):
            var indices = _indices(n, mode)
            var plan = Permutation(indices)
            for sample in range(-2, 7):
                _sample[0, 0](data, indices, plan, mode, sample)
                _sample[1, 0](data, indices, plan, mode, sample)
                _sample[3, 0](data, indices, plan, mode, sample)
                comptime for width in [1, 2, 4, 8, 16]:
                    _sample[2, width](data, indices, plan, mode, sample)
