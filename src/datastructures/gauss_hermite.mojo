"""Gauss-Hermite integration with native compile-time nodes and weights."""

from std.builtin.globals import global_constant
from std.math import isfinite, sqrt
from .quadrature import QuadratureError, _DETotal, _de_value
from ._real_samples import SIMDRealFunction as SIMDIntegrand
from ._quadrature_samples import (
    _scalar_samples,
    _vector_samples,
    _WeightedBlocks,
)
from std.sys import simd_width_of


def _hermite_sequence(order: Int, x: Float64) -> Tuple[Float64, Float64, Int]:
    """Monic H_n, H_(n-1) and the number of roots strictly above x."""
    var previous = Float64(1)
    var current = x
    var negative = False
    var changes = 0
    for j in range(1, order + 1):
        if current != 0:
            changes += Int((current < 0) != negative)
            negative = current < 0
        if j < order:
            var next = x * current - Float64(j) * 0.5 * previous
            previous = current
            current = next
    return current, previous, changes


def _node(order: Int, rank: Int) -> Float64:
    # Rank zero is the largest root. All eigenvalues of the symmetric
    # recurrence matrix have magnitude below its maximum row-sum bound.
    var lo = Float64(0)
    var hi = sqrt(Float64(2 * order))
    for _ in range(64):
        var mid = (lo + hi) * 0.5
        if mid == lo or mid == hi:
            break
        if _hermite_sequence(order, mid)[2] > rank:
            lo = mid
        else:
            hi = mid
    var a = _hermite_sequence(order, lo)[0]
    var b = _hermite_sequence(order, hi)[0]
    return lo if abs(a) < abs(b) else hi


def _hermite_rule[order: Int]() -> Array[Float64, 2 * order]:
    comptime assert (
        1 <= order and order <= 64
    ), "Hermite order must be in 1...64"
    var data = Array[Float64, 2 * order](fill=0)
    var norm = Float64(1.7724538509055160272981675)
    for k in range(1, order):
        norm *= Float64(k) * 0.5
    for i in range((order + 1) // 2):
        var j = order - 1 - i
        var root = Float64(0) if i == j else _node(order, i)
        var previous = _hermite_sequence(order, root)[1]
        # The derivative at a zero is n times the previous polynomial.
        var weight = norm / (Float64(order) * previous * previous)
        data[i] = -root
        data[j] = root
        data[order + i] = weight
        data[order + j] = weight
    return data^


def _gaussian[
    order: Int
](
    fill: Some[def(mut Array[Float64, order]) raises QuadratureError]
) raises QuadratureError -> Float64:
    comptime table = _hermite_rule[order]()
    ref data = global_constant[table]()
    var a = Array[Float64, order](fill=0)
    for i in range(order):
        a[i] = data[i]
    fill(a)
    var sum = _DETotal()
    comptime w = simd_width_of[Float64]()
    comptime V = SIMD[.float64, w]
    var blocks = _WeightedBlocks[w]()
    # Reflected pairs use the same lane and weight. Place the single
    # central node on the left and leave its partner zero.
    comptime half = (order + 1) // 2
    for i in range(0, half, w):
        var left = V(0)
        var right = V(0)
        var weights = V(0)
        for j in range(min(w, half - i)):
            left[j] = a[i + j]
            weights[j] = data[order + i + j]
            if i + j < order // 2:
                right[j] = a[order - 1 - i - j]
        blocks.add_pair(sum, left, right, weights)
    blocks.flush(sum)
    var value = _de_value(sum.signed.value(), sum.exponent)
    if not isfinite(value):
        raise QuadratureError.arithmetic_failure
    return value


def gauss_hermite[
    order: Int = 15
](f: Some[def(Float64) -> Float64]) raises QuadratureError -> Float64:
    """Approximate the whole-line integral of exp(-x*x) times f(x).

    Use order 1 through 64. Visit nodes in ascending order exactly
    once. Stop on a nonfinite sample and reject an unrepresentable
    result. No normalization or error estimate. Borrow f without
    retaining it or undoing effects. O(order) work plus calls, with
    O(order) read-only coefficients and O(order) temporary storage.
    """

    def fill(mut x: Array[Float64, order]) raises QuadratureError {f}:
        _scalar_samples(f, x, order)

    return _gaussian[order](fill)


def gauss_hermite[
    order: Int = 15, width: Int = 1
](f: Some[SIMDIntegrand]) raises QuadratureError -> Float64:
    """As the scalar rule, evaluating groups of 1, 2, 4 or 8 with scalar tails.

    Reject the first nonfinite group. Each node is evaluated once.
    """

    def fill(mut x: Array[Float64, order]) raises QuadratureError {f}:
        _vector_samples[width, order](f, x, order)

    return _gaussian[order](fill)
