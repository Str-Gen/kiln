"""Native scalar/SIMD benchmark; protocol: docs/dynamic-bitset-simd.md."""
from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import DynamicBitSet


@no_inline
def operation[
    width: Int, op: Int
](lhs: DynamicBitSet, rhs: DynamicBitSet, iteration: Int) raises -> UInt64:
    comptime if op == 3:
        return UInt64(black_box(lhs).count[width]())
    elif op == 4:
        return UInt64(black_box(lhs).intersection_count[width](black_box(rhs)))
    elif op == 6:
        var intersection = black_box(lhs).bit_and[width](black_box(rhs))
        return UInt64(black_box(intersection).count[width]())
    else:
        var result: DynamicBitSet
        comptime if op == 0:
            result = black_box(lhs).bit_and[width](black_box(rhs))
        elif op == 1:
            result = black_box(lhs).bit_or[width](black_box(rhs))
        elif op == 2:
            result = black_box(lhs).bit_xor[width](black_box(rhs))
        else:
            result = DynamicBitSet(black_box(len(lhs)), True)
        keep(result)
        if len(result._words) == 0:
            return 0
        return UInt64(black_box(result).test(iteration % len(result)))


def measure[
    width: Int, op: Int
](lhs: DynamicBitSet, rhs: DynamicBitSet, distribution: Int) raises:
    var iterations = max(4, min(10000, 1048576 // max(1, len(lhs._words))))
    for sample in range(-2, 7):
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for iteration in range(iterations):
            checksum += operation[width, op](lhs, rhs, iteration)
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(
                "mojo",
                width,
                len(lhs),
                distribution,
                op,
                sample,
                iterations,
                Float64(elapsed) / Float64(iterations),
                checksum,
                sep=",",
            )


def main() raises:
    print(
        "engine,width,bits,distribution,operation,sample,iterations,ns_per_op,checksum"
    )
    for n in [0, 65, 257, 4099, 65539, 1048583, 16777219, 134217731]:
        for distribution in range(4):
            var lhs = DynamicBitSet(n)
            var rhs = DynamicBitSet(n)
            var state = UInt64(20261005)
            for i in range(len(lhs._words)):
                var a = ~UInt64(0)
                var b = ~UInt64(0)
                # AND six pseudorandom words for a sparse distribution.
                for j in range(6):
                    state = state * 6364136223846793005 + 1442695040888963407
                    if j == 0 or distribution == 2:
                        a &= state ^ (state >> 32)
                    state = state * 6364136223846793005 + 1442695040888963407
                    if j == 0 or distribution == 2:
                        b &= state ^ (state >> 32)
                if distribution == 0:
                    a = 0
                    b = 0
                elif distribution == 3:
                    a = ~UInt64(0)
                    b = ~UInt64(0)
                lhs._words[i] = a
                rhs._words[i] = b
            lhs._mask_tail()
            rhs._mask_tail()
            comptime for exponent in range(4):
                comptime width = 1 << exponent
                comptime for op in range(5):
                    measure[width, op](lhs, rhs, distribution)
                measure[width, 6](lhs, rhs, distribution)
            # Construction is independent of kernel width, measured separately.
            measure[1, 5](lhs, rhs, distribution)
