"""First and second derivatives from a local discrete polynomial fit."""

from std.collections import Array, ImmSpan
from std.math import isfinite
from std.sys import size_of
from ._compensated import _Compensated
from .series_sum import SeriesAccumulator, CompensatedSeries


union LanczosError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid sampling geometry, input position or arithmetic result."""

    case invalid_radius()
    case invalid_spacing()
    case invalid_degree()
    case insufficient_samples()
    case out_of_bounds(Int)
    case nonfinite_sample(Int)
    case nonfinite_result()


def _validate_samples[
    width: Int
](a: ImmSpan[Float64, _], offset: Int) raises LanczosError:
    var i = 0
    comptime if width > 1:
        var src = a.unsafe_ptr()
        while i <= len(a) - width:
            # SAFETY: this full group fits the borrowed Float64 span.
            if not isfinite(
                src.unsafe_load[width=width, alignment=8](i)
            ).reduce_and():
                break
            i += width
    while i < len(a):
        if not isfinite(a[i]):
            raise LanczosError.nonfinite_sample(offset + i)
        i += 1


struct LanczosDerivative[order: Int = 1](Copyable, Movable, Sized):
    """Differentiate the least-squares fit to 2*radius+1 uniform samples.

    Select order 1 or 2. Interior windows slide by one. At each end
    evaluate a single fit at all remaining positions. Keep the basis
    and derivative factors instead of a dense matrix of boundary rows.
    Copies own O(radius*degree) coefficients. Moves cost O(1). No
    references escape. Reject nonfinite samples and results.
    """

    var _radius: Int
    var _degree: Int
    var _scale: Float64
    var _basis: List[Float64]
    var _edge: List[Float64]
    var _center: List[Float64]

    def __init__(
        out self, spacing: Float64, radius: Int = 18, degree: Int = 3
    ) raises LanczosError:
        """Build a reusable filter in O(radius*degree) time and space.

        Require positive finite spacing and representable nonzero
        derivative scale, positive radius and 2 <= degree <= min(8,2r).
        Check table storage sizes before allocating.
        """
        comptime assert Self.order in (1, 2), "Lanczos order must be 1 or 2"
        if radius < 1 or radius > (Int.max - 1) // 2:
            raise LanczosError.invalid_radius()
        var n = 2 * radius + 1
        if degree < 2 or degree > 8 or degree >= n:
            raise LanczosError.invalid_degree()
        if n > Int.max // size_of[Float64]() // (degree + 1):
            raise LanczosError.invalid_radius()
        if not isfinite(spacing) or spacing <= 0:
            raise LanczosError.invalid_spacing()
        var scale = (1 / Float64(radius)) / spacing
        comptime if Self.order == 2:
            scale *= scale
        if scale <= 0 or not isfinite(scale):
            raise LanczosError.invalid_spacing()
        self._radius = radius
        self._degree = degree
        self._scale = scale
        self._basis = List[Float64](length=(degree + 1) * n, fill=1)
        self._edge = List[Float64](length=(degree + 1) * radius, fill=0)
        self._center = List[Float64](length=radius + 1, fill=0)
        self._build()

    def __len__(self) -> Int:
        """Return the minimum input length in O(1)."""
        return 2 * self._radius + 1

    def _build(mut self) raises LanczosError:
        var r = self._radius
        var n = len(self)
        var beta = Array[Float64, 9](fill=0)
        var norm = Array[Float64, 9](fill=0)
        norm[0] = Float64(n)
        # Discrete monic polynomials on the symmetric grid [-1,1].
        # Orthogonality removes every term below degree k-2. The
        # coefficient on degree k-1 is zero by symmetry.
        for k in range(1, self._degree + 1):
            if k > 1:
                beta[k] = norm[k - 1] / norm[k - 2]
            var sum = _Compensated()
            for j in range(n):
                var x = Float64(j - r) / Float64(r)
                var v = x * self._basis[(k - 1) * n + j]
                if k > 1:
                    v -= beta[k] * self._basis[(k - 2) * n + j]
                self._basis[k * n + j] = v
                sum.add(v * v)
            norm[k] = sum.value()
            if norm[k] <= 0 or not isfinite(norm[k]):
                raise LanczosError.nonfinite_result()

        # Differentiate the same recurrence once or twice. At zero
        # collapse the sum over degrees into one weight per distance.
        for i in range(r + 1):
            var x = Float64(i - r) / Float64(r)
            var d = Float64(0)
            var dd = Float64(0)
            var last_d = Float64(0)
            var last_dd = Float64(0)
            for k in range(1, self._degree + 1):
                comptime if Self.order == 2:
                    var next_dd = 2 * d + x * dd - beta[k] * last_dd
                    last_dd = dd
                    dd = next_dd
                var next_d = (
                    self._basis[(k - 1) * n + i] + x * d - beta[k] * last_d
                )
                last_d = d
                d = next_d
                var weight = (d if Self.order == 1 else dd) / norm[k]
                if not isfinite(weight):
                    raise LanczosError.nonfinite_result()
                if i == r:
                    for j in range(1, r + 1):
                        self._center[j] += weight * self._basis[k * n + r + j]
                else:
                    self._edge[k * r + i] = weight

    def _project[
        P: SeriesAccumulator
    ](self, a: ImmSpan[Float64, _], reverse: Bool) -> Array[Float64, 9]:
        var out = Array[Float64, 9](fill=0)
        var n = len(self)
        var base = a[self._radius]
        for k in range(Self.order, self._degree + 1):
            var total = Float64(0)
            var carry = Float64(0)
            for j in range(n):
                var v = a[n - 1 - j if reverse else j] - base
                total, carry = P.add[1](
                    total, carry, v * self._basis[k * n + j]
                )
            out[k] = total + carry
        return out^

    def _boundary[
        P: SeriesAccumulator
    ](
        self, c: Array[Float64, 9], i: Int, reverse: Bool
    ) raises LanczosError -> Float64:
        var total = Float64(0)
        var carry = Float64(0)
        for k in range(Self.order, self._degree + 1):
            total, carry = P.add[1](
                total, carry, c[k] * self._edge[k * self._radius + i]
            )
        var y = (total + carry) * self._scale
        if not isfinite(y):
            raise LanczosError.nonfinite_result()
        return -y if reverse and Self.order == 1 else y

    @inline(.always)
    def _interior[
        width: Int, P: SeriesAccumulator
    ](self, a: ImmSpan[Float64, _], i: Int) raises LanczosError -> SIMD[
        .float64, width
    ]:
        comptime V = SIMD[.float64, width]
        var total = V(0)
        var carry = V(0)
        var src = a.unsafe_ptr()
        var center = V(0)
        # SAFETY: callers ensure i >= radius and
        # i + width <= len(a) - radius. Each shifted group is live.
        comptime if Self.order == 2:
            center = src.unsafe_load[width=width, alignment=8](i)
        for j in range(1, self._radius + 1):
            var left = src.unsafe_load[width=width, alignment=8](i - j)
            var right = src.unsafe_load[width=width, alignment=8](i + j)
            var delta: V
            comptime if Self.order == 1:
                delta = right - left
            else:
                delta = (left - center) + (right - center)
            total, carry = P.add[width](total, carry, delta * self._center[j])
        var value = (total + carry) * self._scale
        if not isfinite(value).reduce_and():
            raise LanczosError.nonfinite_result()
        return value

    def at[
        P: SeriesAccumulator = CompensatedSeries
    ](self, data: ImmSpan[Float64, _], i: Int) raises LanczosError -> Float64:
        """Evaluate at i in [0,len(data)), requiring a complete window.

        Borrow without mutation. Check only the selected window for
        finite samples. Report the first bad index in input coordinates.
        Interior work is O(radius), edge work O(radius*degree). Use
        O(degree+1) scratch with the same policy as apply.
        """
        var n = len(data)
        if n < len(self):
            raise LanczosError.insufficient_samples()
        if i < 0 or i >= n:
            raise LanczosError.out_of_bounds(i)
        var r = self._radius
        var start = min(max(i - r, 0), n - len(self))
        var window = data[start : start + len(self)]
        _validate_samples[1](window, start)
        if i >= r and i < n - r:
            return self._interior[1, P](data, i)
        var reverse = i >= n - r
        var projection = self._project[P](window, reverse)
        return self._boundary[P](
            projection, n - 1 - i if reverse else i, reverse
        )

    def apply[
        width: Int = 1, P: SeriesAccumulator = CompensatedSeries
    ](self, data: ImmSpan[Float64, _]) raises LanczosError -> List[Float64]:
        """Produce a fresh length-n list without modifying the input.

        Require at least one full window and finite samples. Report the
        first nonfinite position. Discard partial results on failure.
        For constant-cost P use O(n*radius+degree*radius) time, O(n)
        output and O(degree+width) scratch. Evaluate adjacent interior
        points in groups of 1, 2, 4 or 8 with a scalar tail.
        """
        comptime assert width in (
            1,
            2,
            4,
            8,
        ), "Lanczos width must be 1, 2, 4 or 8"
        var n = len(data)
        var r = self._radius
        if n < len(self):
            raise LanczosError.insufficient_samples()
        _validate_samples[width](data, 0)
        var result = List[Float64](length=n, fill=0)
        var left = self._project[P](data[: len(self)], False)
        var right = self._project[P](data[n - len(self) :], True)
        for j in range(r):
            result[j] = self._boundary[P](left, j, False)
            result[n - 1 - j] = self._boundary[P](right, j, True)
        var i = r
        comptime if width > 1:
            var dst = result.unsafe_ptr()
            while i <= n - r - width:
                # SAFETY: [i,i+width) lies within the output. Both
                # radius-wide halos lie entirely within the input.
                var y = self._interior[width, P](data, i)
                dst.unsafe_store[width=width, alignment=8](i, y)
                i += width
        while i < n - r:
            result[i] = self._interior[1, P](data, i)
            i += 1
        return result^
