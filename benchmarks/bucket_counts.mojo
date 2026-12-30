"""Time plan construction separately from scalar and SIMD histograms."""
from std.collections import ImmSpan
from datastructures import SampleSplitters, bucket_counts_simd
from value_timing import header, measure


def _setup(values: ImmSpan[Int32, _]) raises -> UInt64:
    var plan = SampleSplitters[Int32](values, 8)
    var result = UInt64(0)
    for cut in plan.cuts():
        result = result * 65599 + UInt64(cut)
    return result


def _counts[
    width: Int
](mode: Int, plan: SampleSplitters[Int32], values: ImmSpan[Int32, _]) raises:
    var n = len(values)

    def count() {plan, values} -> UInt64:
        var bins = bucket_counts_simd[width](plan, values)
        var result = UInt64(0)
        for size in bins:
            result = result * 65599 + UInt64(size)
        return result

    var reps = max(1, 8192 // n)
    for sample in range(-2, 7):
        measure(mode, n, width, sample, count, repetitions=reps)


def _run(n: Int, mode: Int) raises:
    var data = List[Int32](capacity=n + 1)
    data.append(-1)
    var x = UInt64(20261230)
    for i in range(n):
        x = x * 6364136223846793005 + 1442695040888963407
        var item = Int32((x >> 33) % 4096)
        data.append(2048 if mode == 5 and i % 23 else item)
    var values = ImmSpan(data)[1:]
    if mode == 0:

        def make() raises {values} -> UInt64:
            return _setup(values)

        for sample in range(-2, 7):
            measure(0, n, 1, sample, make, repetitions=64)
        return
    var b = [2, 8, 17, 32, 8][mode - 1]
    var cuts = List[Int32]()
    for k in range(1, b):
        cuts.append(Int32(4096 * k // b))
    var plan = SampleSplitters[Int32](cuts=cuts)
    comptime for width in [1, 4, 8, 16]:
        _counts[width](mode, plan, values)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        for mode in range(6):
            _run(n, mode)
