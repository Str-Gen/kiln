"""Circular probabilities on one fixed principal interval."""
from std.builtin.globals import global_constant
from std.sys import simd_width_of
from std.math import abs, isfinite, log, pi, sin, sqrt
from ._compensated import _Compensated
from ._special import _wide_exp
from .continuous_distribution import ContinuousDistribution, DistributionError
from .quadrature import _gauss_table


def _arc[
    order: Int, moment: Bool, w: Int = min(8, simd_width_of[Float64]())
](root: Float64, scale: Float64, left: Float64, right: Float64) -> Float64:
    # Integrate in u=max(1,sqrt(k))*abs(theta-mu). This keeps the
    # peak resolved as the concentration grows.
    comptime table = _gauss_table[order]()
    ref g = global_constant[table]()
    var half = 0.5 * (right - left)
    comptime assert order % w == 0
    comptime V = SIMD[.float64, w]
    var total = Float64(0)
    for i in range(0, order, w):
        var node = V(0)
        var weight = V(0)
        comptime for j in range(w):
            node[j] = g[i + j]
            weight[j] = g[i + j + order]
        var u = left + half * (1 + node)
        var s = sin(0.5 * u / scale)
        var v = root * s
        var f = _wide_exp[w](-2 * v * v)
        comptime if moment:
            f *= (2 * s) * s
        var pieces = weight * f
        comptime for j in range(w):
            total += pieces[j]
    return half * total


def _mass(
    root: Float64, scale: Float64, left: Float64, right: Float64
) -> Float64:
    if left >= right:
        return 0
    if left < 8:
        return _arc[16, False](root, scale, left, right)
    return _arc[32, False](root, scale, left, right)


struct VonMisesDistribution(ContinuousDistribution, Copyable, Movable):
    """Circular density on the closed interval mean minus pi to mean plus pi.

    Use radians. Values outside the chosen interval have zero density.
    Own at most 33 tail boundaries. Construction and queries use bounded
    work at Float64 precision.
    """

    var _mu: Float64
    var _root: Float64
    var _scale: Float64
    var _end: Float64
    var _norm: Float64
    var _variance: Float64
    var _tails: List[Float64]

    def __init__(
        out self, mean: Float64 = 0, concentration: Float64 = 1
    ) raises DistributionError:
        """Check finite center, distinct endpoints and finite nonnegative concentration.
        """
        if not isfinite(mean) or mean - pi >= mean or mean + pi <= mean:
            raise DistributionError.invalid_location
        if not isfinite(concentration) or concentration < 0:
            raise DistributionError.invalid_concentration
        self._mu = mean
        self._root = sqrt(concentration)
        self._scale = max(Float64(1), self._root)
        self._end = min(Float64(64), pi * self._scale)
        self._norm = 2 * pi
        self._variance = 1
        self._tails = List[Float64]()
        if concentration == 0:
            return
        var count = Int(self._end * 0.5)
        count += Int(2 * Float64(count) < self._end)
        self._tails = List[Float64](length=count + 1, fill=0)
        var mass = _Compensated()
        var moment = _Compensated()
        for i in range(count - 1, -1, -1):
            var a = 2 * Float64(i)
            var b = min(a + 2, self._end)
            mass.add(_mass(self._root, self._scale, a, b))
            moment.add(_arc[24, True](self._root, self._scale, a, b))
            self._tails[i] = mass.value()
        self._norm = 2 * mass.value()
        self._variance = moment.value() / mass.value()
        for i in range(count):
            self._tails[i] /= self._norm

    def mean(self) -> Float64:
        """Return the chosen center, also used in the uniform limit."""
        return self._mu

    def variance(self) -> Float64:
        """Return circular variance E[1-cos(X-mean)] in constant time."""
        return self._variance

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var live = x.ge(self._mu - pi) & x.le(self._mu + pi)
        var d = live.select(x - self._mu, V(0))
        var v = self._root * sin(d * 0.5)
        var h = (2 * v) * v
        var norm = self._scale / self._norm
        var y = _wide_exp[w](-h) * norm
        var far = h.gt(700)
        if far.reduce_or():
            y = far.select(_wide_exp[w](log(norm) - h), y)
        return live.select(y, V(0))

    def _right(self, u: Float64) -> Float64:
        if u == 0:
            return 0.5
        if u >= self._end:
            return 0
        if self._root == 0:
            return (pi - u) / (2 * pi)
        var j = Int(u * 0.5)
        var edge = min(2 * Float64(j + 1), self._end)
        return min(
            Float64(0.5),
            self._tails[j + 1]
            + _mass(self._root, self._scale, u, edge) / self._norm,
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var tail = SIMD[.float64, w](0)
        for i in range(w):
            if self._mu - pi < x[i] < self._mu + pi:
                tail[i] = self._right(abs(x[i] - self._mu) * self._scale)
        var left = x.le(self._mu)
        return left.select(tail, 1 - tail), left.select(1 - tail, tail)

    def _angle(self, p: Float64) raises DistributionError -> Float64:
        if p == 0:
            return pi
        if p == 0.5:
            return 0
        if self._root == 0:
            return (0.5 - p) * (2 * pi)
        var center = p >= 0.25
        var goal = 0.5 - p if center else p
        var j = 0
        while self._tails[j + 1] > p:
            j += 1
        var a = 2 * Float64(j)
        var b = min(a + 2, self._end)
        var u = (a + b) * 0.5
        if center:
            u = self._norm * goal
        for _ in range(72):
            var v = self._root * sin(0.5 * u / self._scale)
            var density = _wide_exp[1](-2 * v * v) / self._norm
            var value = _mass(
                self._root, self._scale, 0, u
            ) / self._norm if center else self._right(u)
            if value == goal:
                return u / self._scale
            if (value < goal) == center:
                a = u
            else:
                b = u
            var next = (a + b) * 0.5
            if density > 0 and value > 0:
                var step = (
                    (goal - value)
                    / density if center else (log(value) - log(goal))
                    * (value / density)
                )
                var candidate = u + step
                if candidate == u:
                    return u / self._scale
                if a < candidate < b:
                    next = candidate
            if next == a or next == b:
                return next / self._scale
            u = next
        raise DistributionError.convergence_failure

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var y = SIMD[.float64, w](0)
        for i in range(w):
            var a = self._angle(min(p[i], 1 - p[i]))
            y[i] = self._mu + a if (p[i] <= 0.5) == upper else self._mu - a
        return y
