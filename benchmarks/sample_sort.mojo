"""Stable tagged sorting. Run the standalone binary on four physical cores."""
from std.benchmark import keep
from std.collections import MutSpan
from std.sys import simd_width_of
from std.time import perf_counter_ns
from datastructures import sample_sort, SampleSplitters
from value_timing import header


@fieldwise_init
struct Tag(ImplicitlyCopyable):
    var key: Int32
    var index: Int


def _key(row: Tag) -> Int32:
    return row.key


def _before(a: Tag, b: Tag) -> Bool:
    return a.key < b.key


def _bucket_before(a: Tag, b: Tag) -> Bool:
    return a.key // 512 < b.key // 512


def _trial[
    width: Int
](
    data: List[Tag],
    expected: List[Tag],
    mode: Int,
    p: Int,
    plan: SampleSplitters[Int32],
) raises:
    var n = len(data)
    var reps = max(1, 8192 // n)
    var batch = List[Tag](capacity=n * reps)
    var label = 0 if width == 0 else p if width <= 1 else 100 + p
    for sample in range(-2, 7):
        batch.clear()
        for _ in range(reps):
            batch.extend(Span(data))
        var start = perf_counter_ns()
        for j in range(reps):
            var part = MutSpan(batch)[j * n : (j + 1) * n]
            comptime if width == 0:
                sort[stable=True](part, _before)
            elif width < 0:
                var boundaries = plan.scatter(part, key=_key)
                keep(boundaries)
            else:
                sample_sort[width=width](part, _key, workers=p)
            keep(part)
        var elapsed = perf_counter_ns() - start
        var check = UInt64(0)
        for i in range(len(batch)):
            ref want = expected[i % n]
            if batch[i].key != want.key or batch[i].index != want.index:
                raise Error("unstable result")
            check = check * 65599 + UInt64(batch[i].index)
        keep(check)
        if sample >= 0:
            print(
                mode,
                n,
                label,
                sample,
                reps,
                Float64(elapsed) / Float64(reps),
                check,
                sep=",",
            )


def _run(n: Int, mode: Int) raises:
    var data = List[Tag](capacity=n)
    var s = UInt64(20261230)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int32(s >> 33)
        if mode == 1 and i % 23:
            x = 0
        elif mode == 2:
            x = x % 4096
        data.append(Tag(x, i))
    var expected = data.copy()
    var cuts: List[Int32] = [511, 1023, 1535, 2047, 2559, 3071, 3583]
    var plan = SampleSplitters[Int32](cuts=cuts)
    if mode == 2:
        sort[stable=True](expected, _bucket_before)
        _trial[-1](data, expected, mode, 1, plan)
    else:
        sort[stable=True](expected, _before)
        _trial[0](data, expected, mode, 1, plan)
        for p in [1, 2, 4]:
            _trial[1](data, expected, mode, p, plan)
            _trial[simd_width_of[Int32]()](data, expected, mode, p, plan)


def main() raises:
    header()
    for n in [17, 4099, 65539, 131073, 262147, 1048579]:
        for mode in range(3):
            _run(n, mode)
