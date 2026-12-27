"""Positive sums for Poisson mixtures of beta and gamma laws."""
from std.math import abs, expm1, inf, isfinite, log, log1p, sqrt
from ._compensated import _Compensated
from ._gamma_density import _gamma_power
from ._special import _wide_exp
from .continuous_distribution import DistributionError
from .distributions import _gaussian_quantile
from .incomplete_gamma import _Gamma
from .incomplete_beta import _power, _offset
from .inference_distributions import _BetaOdds


@fieldwise_init
struct _Term(ImplicitlyCopyable):
    var mass: Float64
    var lower: Float64
    var upper: Float64
    var power: Float64
    var factor: Float64
    var prefix: Float64


comptime _MAX_TERMS = 16384


def _terms[
    beta: Bool
](a: Float64, b: Float64, mu: Float64) raises DistributionError -> Tuple[
    List[_Term], Int, Int, Float64
]:
    # Relative weights have mode one even when exp(-mu) underflows.
    # Bound the table before converting any large float to an index.
    if mu > Float64(_MAX_TERMS * _MAX_TERMS):
        raise DistributionError.convergence_failure
    var mode = Int(mu)
    var left = List[Float64]()
    var last = Float64(1)
    var total = _Compensated()
    total.add(1)
    var first = mode
    while first > 0 and last > 1e-322:
        if len(left) >= _MAX_TERMS:
            raise DistributionError.convergence_failure
        last *= Float64(first) / mu
        left.append(last)
        total.add(last)
        first -= 1
    var weights = List[Float64]()
    for i in range(len(left)):
        weights.append(left[len(left) - i - 1])
    weights.append(1)
    last = 1
    var j = mode
    while last > 1e-322:
        if len(weights) >= _MAX_TERMS:
            raise DistributionError.convergence_failure
        j += 1
        last *= mu / Float64(j)
        weights.append(last)
        total.add(last)
    var rows = List[_Term](capacity=len(weights))
    var scale = 1 / total.value()
    var cdf = _Compensated()
    var factor = _Compensated()
    var maximum = Float64(0)
    for i in range(len(weights)):
        var mass = weights[i] * scale
        var k = a + Float64(first + i)
        var r: Float64
        comptime if beta:
            r = 1 + (b - 1) / (k + 1)
            if b < 1:
                r = (b + k) / (k + 1)
        else:
            r = 1 / (k + 1)
        if r <= 0 or not isfinite(r):
            raise DistributionError.convergence_failure
        cdf.add(mass)
        var prefix = factor.value()
        maximum = max(maximum, prefix)
        rows.append(_Term(mass, cdf.value(), 0, mass * k, r, prefix))
        factor.add(log(r))
    var sf = _Compensated()
    var cut = len(rows) - 1
    for i in range(len(rows) - 1, -1, -1):
        rows[i].upper = sf.value()
        if sf.value() < 2e-18:
            cut = i
        sf.add(rows[i].mass)
    return rows^, first, cut, maximum


def _gamma_side[
    w: Int, lower: Bool
](
    a: Float64, z: SIMD[.float64, w], u: SIMD[.float64, w]
) raises DistributionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var t = _Gamma.prepare[w](V(a), V(1))
    try:
        var g = _Gamma.evaluate[w](V(a), V(1), z, 0, t)
        var (p, q) = g.values()
        var edge = u.lt(-680)
        if edge.reduce_or():
            var norm = t.left if a <= 1 else log(V(a)) - t.scale
            var lp = a * u - norm
            p = edge.select(_wide_exp[w](lp), p)
            q = edge.select(-expm1(lp), q)
        return p if lower else q
    except:
        raise DistributionError.convergence_failure


struct _Mixture[beta: Bool](Copyable, Movable):
    var a: Float64
    var b: Float64
    var mu: Float64
    var _first: Float64
    var _cut: Int
    var _gain: Float64
    var _rows: List[_Term]
    var _left: _BetaOdds
    var _right: _BetaOdds

    def __init__(
        out self, a: Float64, b: Float64, ncp: Float64
    ) raises DistributionError:
        if ncp < 0 or not isfinite(ncp):
            raise DistributionError.invalid_noncentrality
        self.a = a
        self.b = b
        self.mu = 0.5 * ncp
        var (rows, first, cut, gain) = _terms[Self.beta](a, b, self.mu)
        self._rows = rows^
        self._first = a + Float64(first)
        self._cut = cut
        self._gain = gain
        self._left = _BetaOdds(self._first, b)
        self._right = _BetaOdds(self._first + Float64(cut), b)

    def evaluate[
        w: Int, tails: Bool
    ](self, u: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        # u = log(beta odds) or log(gamma argument). D_j = P_j - P_{j+1}.
        # The derivative with respect to u is (a+j) D_j.
        comptime V = SIMD[.float64, w]
        var a = V(self._first)
        var p = V(0)
        var q = V(0)
        var t: V
        var lp: V
        var lt: V
        comptime if Self.beta:
            var h = _wide_exp[w](-abs(u))
            var f = 1 / (1 + h)
            var tiny = h * f
            t = u.gt(0).select(f, tiny)
            var y = u.gt(0).select(tiny, f)
            var l = -log1p(h)
            lt = l + min(u, V(0))
            var ly = l - max(u, V(0))
            var b = V(self.b)
            lp = a * lt + b * ly - self._left.log_beta
            if min(self._first, self.b) >= 8:
                var scaled = _power[w](
                    a,
                    b,
                    t,
                    y,
                    _offset[w](a, b, t, y),
                    V(self._left.prepared.scale),
                )
                lp = tiny.ge(1e-285).select(scaled, lp)
            comptime if tails:
                q = self._left.tails[w](u, V(0))[1]
                p = self._right.tails[w](u, V(0))[0]
        else:
            t = _wide_exp[w](u)
            lt = u
            lp = _gamma_power[w](a, t)
            var edge = u.lt(-680)
            if edge.reduce_or():
                lp = edge.select(a * u + _gamma_power[w](a, V(1)) + 1, lp)
            comptime if tails:
                q = _gamma_side[w, False](self._first, t, u)
                p = _gamma_side[w, True](self._first + Float64(self._cut), t, u)
        var base = lp - log(a)
        # When the density at the original x is representable but
        # its derivative in u is tiny, retain the common exponent.
        var monotone = (t * self._rows[0].factor).le(1)
        comptime if Self.beta:
            if self._gain < 400:
                monotone = V(1).gt(0)
        var lift = (monotone & base.lt(-400)).select(base, V(0))
        # A long descending recurrence can become stuck at a subnormal
        # quantum while the Poisson weight is still rising. Accumulate
        # the product at a higher common exponent before rounding.
        if self.mu > 64:
            lift = min(lift, V(-320))
        var d = _wide_exp[w](base - lift)
        var low = V(0)
        var high = V(0)
        var derivative = V(0)
        var restart = base.lt(-400) & ~monotone
        for i in range(len(self._rows)):
            ref row = self._rows[i]
            if restart.reduce_or():
                # Earlier D_j can vanish while later terms are normal.
                var exponent = base + row.prefix + Float64(i) * lt
                d = restart.select(_wide_exp[w](exponent - lift), d)
                restart &= exponent.lt(-400)
            var add = d * row.power
            derivative += add
            comptime if tails:
                if i < self._cut:
                    low = d.fma(V(row.lower), low)
                high = d.fma(V(row.upper), high)
            var ratio = t * row.factor
            if i >= self._cut:
                # The Poisson mass is decreasing here. Once the full
                # term does too, test the remaining geometric tail.
                var r = ratio * (self.mu / Float64(i + 1))
                var done = r.lt(0.25) & add.le(derivative * 1e-18)
                comptime if tails:
                    done &= (d * row.upper).le(high * 1e-18)
                if (done & ~restart).reduce_and():
                    break
                d = (done & ~restart).select(V(0), d)
            d *= ratio
        var tiny = lift.lt(0)
        if tiny.reduce_or():
            low = tiny.select(_wide_exp[w](log(low) + lift), low)
            high = tiny.select(_wide_exp[w](log(high) + lift), high)
        p += low
        q += high
        var use = p.le(q)
        var small = use.select(p, q)
        var slope = log(derivative) + lift
        if not (small.ge(0) & small.le(1) & slope.eq(slope)).reduce_and():
            raise DistributionError.convergence_failure
        return use.select(small, 1 - small), use.select(1 - small, small), slope

    def inverse[
        w: Int, upper: Bool, unit: Bool
    ](
        self, prob: SIMD[.float64, w], shift: Float64
    ) raises DistributionError -> SIMD[.float64, w]:
        # Solve in the log coordinate. The requested lower/upper side
        # can be different in every lane. Always target the smaller one.
        comptime V = SIMD[.float64, w]
        var active = prob.gt(0) & prob.lt(1)
        var p = active.select(min(prob, 1 - prob), V(0.5))
        var lp = log(p)
        var high = prob.le(0.5) if upper else prob.gt(0.5)
        var mean = self.a + self.mu
        var center = log(mean)
        var variance = (1 + self.mu / mean) / mean
        var lo = V(-746 + shift)
        var hi = V(710 + shift)
        comptime if Self.beta:
            center -= log(self.b)
            variance += 1 / self.b
            comptime if unit:
                hi = V(38)
        else:
            hi = V(709.3)
        var z = _gaussian_quantile[w, False](p, 0, 1)
        var u = min(hi, max(lo, center + sqrt(variance) * high.select(-z, z)))
        comptime if not Self.beta:
            u = min(u, V(log(mean + 1000 * sqrt(mean) + 1600)))
        var result = V(0)
        for _ in range(128):
            if not active.reduce_or():
                break
            var (l, r, slope) = self.evaluate[w, True](u)
            var y = high.select(r, l)
            if (active & ~isfinite(y)).reduce_or():
                raise DistributionError.convergence_failure
            var up = high.select(y.gt(p), y.lt(p))
            lo = (up & active).select(u, lo)
            hi = (~up & active).select(u, hi)
            var ly = log(y)
            var delta = (ly - lp) * _wide_exp[w](ly - slope)
            var v = u + high.select(delta, -delta)
            var tol = Float64(4e-15) * (1 + abs(u))
            var done = (
                (hi - lo).le(tol) | y.eq(p) | (y.gt(0) & abs(delta).le(tol))
            )
            result = (active & done).select(u, result)
            active &= ~done
            var safe = v.gt(lo) & v.lt(hi)
            u = active.select(safe.select(v, (lo + hi) * 0.5), V(center))
        if active.reduce_or():
            raise DistributionError.convergence_failure
        var finite: V
        var end: V
        comptime if unit:
            var h = _wide_exp[w](-abs(result))
            finite = result.gt(0).select(1 - h / (1 + h), h / (1 + h))
            end = V(1)
        else:
            finite = _wide_exp[w](result - shift)
            end = V(inf[.float64]())
        var start = prob.eq(1) if upper else prob.eq(0)
        var stop = prob.eq(0) if upper else prob.eq(1)
        return start.select(V(0), stop.select(end, finite))
