"""Shared checked lanes and Euler–Maclaurin coefficients."""

from std.collections import Array, ImmSpan
from std.math import exp, floor, isfinite


union SpecialFunctionError(Equatable, ImplicitlyCopyable, Writable):
    """Report unequal shapes or the first failing input position.

    Index from zero within a borrowed batch. A scalar uses zero.
    A pole is a singular argument. Domain denotes a finite input
    outside an operation's other restrictions. Overflow includes
    unrepresentable finite arguments formed by a requested offset.
    """

    case length_mismatch()
    case nonfinite_argument(Int)
    case pole(Int)
    case domain(Int)
    case overflow(Int)
    case convergence_failure(Int)


def _special_width[w: Int]():
    comptime assert w in (1, 2, 4, 8), "invalid special function width"


def _real_domain[w: Int](x: SIMD[.float64, w]) -> SIMD[.bool, w]:
    return isfinite(x) & (x.gt(0) | x.ne(floor(x)))


def _check_real[
    w: Int
](
    x: SIMD[.float64, w], valid: SIMD[.bool, w], y: SIMD[.float64, w], base: Int
) raises SpecialFunctionError:
    if (valid & isfinite(y)).reduce_and():
        return
    for lane in range(w):
        if not isfinite(x[lane]):
            raise SpecialFunctionError.nonfinite_argument(base + lane)
        if not valid[lane]:
            raise SpecialFunctionError.pole(base + lane)
        if not isfinite(y[lane]):
            raise SpecialFunctionError.overflow(base + lane)


def _special_values[
    w: Int
](
    xs: ImmSpan[Float64, _],
    kernel: Some[
        def(
            SIMD[.float64, w], Int
        ) raises SpecialFunctionError -> SIMD[.float64, w]
    ],
) raises SpecialFunctionError -> List[Float64]:
    _special_width[w]()
    return _special_blocks[w](xs, kernel)


def _special_blocks[
    w: Int, result_type: DType = .float64
](
    xs: ImmSpan[Float64, _],
    kernel: Some[
        def(
            SIMD[.float64, w], Int
        ) raises SpecialFunctionError -> SIMD[result_type, w]
    ],
) raises SpecialFunctionError -> List[Scalar[result_type]]:
    # Callers validate the public width before optional unrolling.
    comptime assert w in (
        1,
        2,
        4,
        8,
        16,
    ), "invalid special function width after unrolling"
    var result = List[Scalar[result_type]](length=len(xs), fill=0)
    var src = xs.unsafe_ptr()
    var dst = result.unsafe_ptr()
    var i = 0
    while i <= len(xs) - w:
        # SAFETY: disjoint full groups within both live spans.
        var x = src.unsafe_load[width=w](i)
        dst.unsafe_store[width=w](i, kernel(x, i))
        i += w
    if i < len(xs):
        # Repeat the first remaining point so padding cannot create
        # an error earlier than a live lane.
        var x = SIMD[.float64, w](xs[i])
        for j in range(1, len(xs) - i):
            x[j] = xs[i + j]
        var y = kernel(x, i)
        for j in range(len(xs) - i):
            result[i + j] = y[j]
    return result^


@inline(.always)
def _four_way[
    n: Int, table: Array[Float64, n], w: Int
](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Horner in x^4 with independent chains for degrees 4j+k.
    # This leaves only two dependent FMAs after the four chains.
    comptime assert n >= 4 and n % 4 == 0
    comptime V = SIMD[.float64, w]
    var u = x * x
    var z = u * u
    var c = Array[V, 4](fill=0)
    comptime for j in range(4):
        comptime last = table[n - 4 + j]
        var total = V(last)
        comptime for k in range(n // 4 - 2, -1, -1):
            comptime f = table[4 * k + j]
            total = total.fma(z, V(f))
        c[j] = total
    return c[3].fma(x, c[2]).fma(u, c[1].fma(x, c[0]))


def _bernoulli[k: Int]() -> Float64:
    # Even Bernoulli number B_{2k}, from the generating function
    # t/(exp(t)-1). Keep the fractions until compile-time division.
    comptime assert 1 <= k <= 10
    comptime if k == 1:
        return Float64(1) / 6
    elif k == 2 or k == 4:
        return -Float64(1) / 30
    elif k == 3:
        return Float64(1) / 42
    elif k == 5:
        return Float64(5) / 66
    elif k == 6:
        return -Float64(691) / 2730
    elif k == 7:
        return Float64(7) / 6
    elif k == 8:
        return -Float64(3617) / 510
    elif k == 9:
        return Float64(43867) / 798
    else:
        return -Float64(174611) / 330


def _stirling_coefficient[k: Int]() -> Float64:
    return _bernoulli[k]() / Float64((2 * k) * (2 * k - 1))


def _stirling_correction[
    w: Int, terms: Int = 10
](inverse: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # The correction to (x-1/2) log(x) - x + log(2*pi)/2.
    comptime V = SIMD[.float64, w]
    var t = inverse * inverse
    var c = V(_stirling_coefficient[terms]())
    comptime for k in range(terms - 1, 0, -1):
        c = c.fma(t, V(_stirling_coefficient[k]()))
    return c * inverse


def _wide_exp[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # The pinned exp kernel can flush subnormals or saturate before
    # the top of the finite range. Split the argument at both ends.
    var split = abs(x).gt(700)
    if not split.reduce_or():
        return exp(x)
    var y = exp(split.select(x * 0.5, x))
    return split.select(y * y, y)
