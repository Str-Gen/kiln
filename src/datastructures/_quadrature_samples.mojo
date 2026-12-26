"""Bounded evaluation for scalar and SIMD quadrature callbacks."""

from std.math import frexp, ldexp, isfinite
from ._compensated import _compensated_add, _Compensated
from ._real_samples import SIMDRealFunction, _fill_samples
from .quadrature import QuadratureError, _DETotal, _de_scale


def _scalar_samples[
    size: Int
](
    f: Some[def(Float64) -> Float64],
    mut points: Array[Float64, size],
    count: Int,
) raises QuadratureError:
    for i in range(count):
        var y = f(points[i])
        if not isfinite(y):
            raise QuadratureError.nonfinite_evaluation
        points[i] = y


def _vector_samples[
    width: Int, size: Int
](
    f: Some[SIMDRealFunction], mut points: Array[Float64, size], count: Int
) raises QuadratureError:
    comptime assert width in (1, 2, 4, 8), "invalid integration width"
    if not _fill_samples[width, size](f, points, count):
        raise QuadratureError.nonfinite_evaluation


struct _WeightedBlocks[width: Int]:
    # The largest grid has fewer than 2^21 nodes. Normal products in
    # this range can accumulate without overflowing the absolute sum.
    # Keep truly extreme products on the exponent-tracked scalar path.
    comptime V = SIMD[.float64, Self.width]
    var _sum: Self.V
    var _carry: Self.V
    var _mass: Self.V

    def __init__(out self):
        self._sum = Self.V(0)
        self._carry = Self.V(0)
        self._mass = Self.V(0)

    @inline(.always)
    def _safe(self, y: Self.V, weight: Self.V, product: Self.V) -> Bool:
        var magnitude = abs(product)
        return (
            (magnitude.ge(1e-290) | y.eq(0) | weight.eq(0))
            & magnitude.le(1e280)
        ).reduce_and()

    @inline(.always)
    def _accumulate(mut self, product: Self.V):
        self._sum, self._carry = _compensated_add[Self.width](
            self._sum, self._carry, product
        )
        self._mass += abs(product)

    @inline(.always)
    def add(mut self, mut total: _DETotal, y: Self.V, weight: Self.V):
        var product = y * weight
        if self._safe(y, weight, product):
            self._accumulate(product)
        else:
            for i in range(Self.width):
                total.add(y[i], weight[i])

    @inline(.always)
    def add_pair(
        mut self,
        mut total: _DETotal,
        left: Self.V,
        right: Self.V,
        weight: Self.V,
    ):
        var a = left * weight
        var b = right * weight
        if self._safe(left, weight, a) and self._safe(right, weight, b):
            self._accumulate(a)
            self._accumulate(b)
        else:
            # Keep each reflected pair together even if only one
            # product needs scaling. Large opposite terms then cancel
            # before an exponent change for the next pair.
            for i in range(Self.width):
                total.add(left[i], weight[i])
                total.add(right[i], weight[i])

    def flush(self, mut total: _DETotal):
        var mass = self._mass.reduce_add()
        if mass == 0:
            return
        var signed = _Compensated()
        for i in range(Self.width):
            signed.add(self._sum[i])
            signed.add(self._carry[i])
        var pair = frexp(mass)
        var e = Int(pair[1])
        total._align(e)
        var d = e - total.exponent
        total.signed.add(_de_scale(ldexp(signed.value(), Int32(-e)), d))
        total.magnitude += _de_scale(pair[0], d)
