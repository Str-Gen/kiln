"""Fixed and adaptive Chebyshev interpolation at the roots of T_n."""

from std.collections import ImmSpan
from std.math import abs, cos, sin, pi, iota, frexp, isfinite
from ._real_samples import SIMDRealFunction
from ._real_fft import _real_fft
from ._binary_scale import _rescale
from ._special import SpecialFunctionError, _special_width
from .chebyshev import ChebyshevSeries, _Window


@inline(.always)
def _nodes[w: Int](i: Int, n: Int, window: _Window) -> SIMD[.float64, w]:
    # Using sine about the midpoint makes the central root exactly
    # zero for odd n. Clamp the final padded lanes to the last root.
    comptime V = SIMD[.float64, w]
    var j = iota[.float64, w](Float64(i))
    j = j.gt(Float64(n - 1)).select(V(Float64(n - 1)), j)
    var y = sin((Float64(n - 1) - 2 * j) * (Float64(pi) / Float64(2 * n)))
    var x: V
    if window.length < 1e-250:
        x = ((y + 1) * 0.5).fma(V(window.length), V(window.lo))
    else:
        x = y.fma(V(0.5 * window.length), V(0.5 * window.total)) / window.factor
    x = x.gt(window.hi).select(V(window.hi), x)
    return x.lt(window.lo).select(V(window.lo), x)


def _coefficients[
    w: Int
](
    f: Some[def(SIMD[.float64, w]) -> SIMD[.float64, w]],
    window: _Window,
    n: Int,
) raises SpecialFunctionError -> List[Float64]:
    comptime V = SIMD[.float64, w]
    # Even samples in order followed by odd samples in reverse.
    # This permutation makes the real DCT-II a single n-point FFT.
    var a = List[Float64](length=n, fill=0)
    var peak = V(0)
    for i in range(0, n, w):
        var x = _nodes[w](i, n, window)
        var y = f(x)
        if not isfinite(y).reduce_and():
            for j in range(min(w, n - i)):
                if not isfinite(y[j]):
                    raise SpecialFunctionError.nonfinite_argument(i + j)
        peak = abs(y).gt(peak).select(abs(y), peak)
        comptime for j in range(w):
            if i + j < n:
                var k = (i + j) // 2
                a[k if (i + j) % 2 == 0 else n - 1 - k] = y[j]
    var magnitude = peak.reduce_max()
    if magnitude == 0:
        return a^
    # Leave room for an unnormalized FFT and Bluestein products.
    var shift = 0
    if magnitude > 1e200 or magnitude < 1e-200:
        shift = Int(frexp(magnitude)[1])
        for i in range(n):
            a[i] = _rescale(a[i], -shift)
    var data = _real_fft[w](a)
    var scale = 2 / Float64(n)
    a[0] = scale * data.real[0]
    var k = 1
    var step = Float64(pi) / Float64(2 * n)
    var re = data.real.unsafe_ptr()
    var im = data.imag.unsafe_ptr()
    var dst = a.unsafe_ptr()
    # F[n−k] is the conjugate of F[k]. Rotate once to obtain both
    # coefficients and process an even Nyquist singleton separately.
    while k <= (n - 1) // 2 - w + 1:
        var theta = iota[.float64, w](Float64(k)) * step
        var c = cos(theta)
        var s = sin(theta)
        # SAFETY: [k,k+w) is in the positive FFT prefix, below
        # n/2. The reflected group occupies [n-k-w+1,n-k].
        var r = re.unsafe_load[width=w](k)
        var t = im.unsafe_load[width=w](k)
        var u = c.fma(r, s * t) * scale
        var v = s.fma(r, -c * t) * scale
        var reverse = V(0)
        comptime for j in range(w):
            reverse[j] = v[w - 1 - j]
        dst.unsafe_store[width=w](k, u)
        dst.unsafe_store[width=w](n - k - w + 1, reverse)
        k += w
    while k <= n // 2:
        var theta = Float64(k) * step
        var c = cos(theta)
        var s = sin(theta)
        var r = data.real[k]
        var t = data.imag[k]
        a[k] = c.fma(r, s * t) * scale
        if n - k > k:
            a[n - k] = s.fma(r, -c * t) * scale
        k += 1
    if shift:
        for i in range(n):
            a[i] = _rescale(a[i], shift)
    return a^


def _fit[
    w: Int, adaptive: Bool
](
    f: Some[def(SIMD[.float64, w]) -> SIMD[.float64, w]],
    lower: Float64,
    upper: Float64,
    var n: Int,
    tolerance: Float64,
    grids: Int,
) raises SpecialFunctionError -> ChebyshevSeries:
    _special_width[w]()
    var window = _Window(lower, upper)
    if n < 1 or n > 16777216 or grids < 1 or grids > 16:
        raise SpecialFunctionError.domain(0)
    comptime if adaptive:
        if not isfinite(tolerance):
            raise SpecialFunctionError.nonfinite_argument(0)
        if tolerance <= 0 or tolerance >= 1:
            raise SpecialFunctionError.domain(0)
    for _ in range(grids):
        var c = _coefficients[w](f, window, n)
        comptime if not adaptive:
            return ChebyshevSeries(window, c^)
        else:
            var largest = Float64(0)
            for i in range(n):
                if not isfinite(c[i]):
                    raise SpecialFunctionError.overflow(i)
                largest = max(largest, abs(c[i]))
            if largest == 0:
                c.clear()
                return ChebyshevSeries(window, c^)
            var retained = n
            while retained > 0 and abs(c[retained - 1]) / largest < tolerance:
                retained -= 1
            if retained <= n - 10:
                # A short series should not keep the full FFT buffer.
                return ChebyshevSeries(c[:retained], lower, upper)
            n *= 2
    raise SpecialFunctionError.convergence_failure(0)


def chebyshev_interpolate(
    f: Some[def(Float64) -> Float64],
    n: Int,
    lower: Float64 = -1,
    upper: Float64 = 1,
) raises SpecialFunctionError -> ChebyshevSeries:
    """Own n coefficients interpolating f at the mapped roots of T_n.

    Require finite lower < upper and 1 <= n <= 2^24. Visit points
    from largest to smallest. Require finite results and report the
    first failing sample. Raise on coefficient overflow. No mutation
    or retention by Kiln. O(n log(n+1)) work plus n calls, O(n)
    temporary space and n owned coefficients.
    """
    return _fit[1, False](f, lower, upper, n, 0, 1)


def chebyshev_interpolate[
    width: Int = 1
](
    f: Some[SIMDRealFunction], n: Int, lower: Float64 = -1, upper: Float64 = 1
) raises SpecialFunctionError -> ChebyshevSeries:
    """As chebyshev_interpolate with a pure independent lane policy.

    Use width 1, 2, 4 or 8. Make ceil(n/width) calls, repeating
    the last point in unused lanes.
    """

    def evaluate(x: SIMD[.float64, width]) {f} -> SIMD[.float64, width]:
        return f.evaluate[width](x)

    return _fit[width, False](evaluate, lower, upper, n, 0, 1)


def chebyshev_approximate(
    f: Some[def(Float64) -> Float64],
    lower: Float64 = -1,
    upper: Float64 = 1,
    *,
    tolerance: Float64 = 1.1102230246251565e-13,
    max_refinements: Int = 16,
) raises SpecialFunctionError -> ChebyshevSeries:
    """Approximate f by doubling from 256 roots until the tail decays.

    Use finite lower < upper, finite 0 < tolerance < 1 and 1..16
    grids including the first. Stop when ten or more trailing
    coefficients are below tolerance times the largest magnitude
    and discard that entire tail. All-zero samples yield an empty
    series. The stopping test is heuristic. Unresolved frequencies can alias.

    Use chebyshev_interpolate sample order and errors on each grid.
    Raise convergence_failure(0) if the budget runs out. No mutation
    or retention by Kiln. For the largest grid n, O(n log(n+1)) work
    plus fewer than 2n calls, O(n) scratch and O(n) owned space.
    """
    return _fit[1, True](f, lower, upper, 256, tolerance, max_refinements)


def chebyshev_approximate[
    width: Int = 1
](
    f: Some[SIMDRealFunction],
    lower: Float64 = -1,
    upper: Float64 = 1,
    *,
    tolerance: Float64 = 1.1102230246251565e-13,
    max_refinements: Int = 16,
) raises SpecialFunctionError -> ChebyshevSeries:
    """Adaptive approximation with a pure independent lane policy.

    Same contract as chebyshev_approximate. Use width 1, 2, 4 or 8
    for samples and the FFT. Each grid uses n/width calls.
    """

    def evaluate(x: SIMD[.float64, width]) {f} -> SIMD[.float64, width]:
        return f.evaluate[width](x)

    return _fit[width, True](
        evaluate, lower, upper, 256, tolerance, max_refinements
    )
