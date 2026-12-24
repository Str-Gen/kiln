"""Normalize and combine exact values or compare prebuilt pairs."""

from std.benchmark import black_box, keep
from datastructures import FixedRational, compare_rationals
from value_inputs import components, step
from value_timing import header, measure


def score[dtype: DType, //](x: FixedRational[dtype]) -> UInt64:
    return UInt64(x.numerator()) + UInt64(x.denominator()) * 128


def run[dtype: DType](n: Int) raises:
    comptime Q = FixedRational[dtype]
    comptime T = Scalar[dtype]
    var state = UInt64(17497)
    var nums = List[T](capacity=n)
    var dens = List[T](capacity=n)
    var lhs = List[Q](capacity=n)
    var rhs = List[Q](capacity=n)
    for _ in range(n):
        state = step(state)
        var (a, b, c, d) = components(state)
        nums.append(T(a))
        dens.append(T(b))
        lhs.append(Q(T(a), T(b)))
        rhs.append(Q(T(c), T(d)))
    for sample in range(-2, 7):
        comptime if dtype == DType.int64:

            def build() raises {nums, dens} -> UInt64:
                var sum = UInt64(0)
                for i in range(len(black_box(nums))):
                    sum += score(Q(nums[i], dens[i]))
                return sum

            def add() raises {lhs, rhs} -> UInt64:
                var sum = UInt64(0)
                for i in range(len(black_box(lhs))):
                    sum += score(lhs[i] + rhs[i])
                return sum

            def multiply() raises {lhs, rhs} -> UInt64:
                var sum = UInt64(0)
                for i in range(len(black_box(lhs))):
                    sum += score(lhs[i] * rhs[i])
                return sum

            measure(0, n, 0, sample, build)
            measure(1, n, 0, sample, add)
            measure(2, n, 0, sample, multiply)
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def compare() raises {lhs, rhs} -> UInt64:
                        var result = compare_rationals[w](
                            black_box(lhs), black_box(rhs)
                        )
                        keep(result)
                        var sum = UInt64(0)
                        for x in result:
                            sum += UInt64(x + 1)
                        return sum

                    measure(
                        3 if dtype == DType.int64 else 4, n, w, sample, compare
                    )


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        run[.int64](n)
        run[.int32](n)
