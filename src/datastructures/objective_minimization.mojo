"""Bounded scalar search, first-order updates and reproducible box search."""
from std.collections import ImmSpan
from std.math import isfinite, nextafter
from std.sys import size_of
from ._probability import _load_tail
from .differential_evolution import ContinuousObjective
from .lbfgs import DifferentiableObjective
from .random_words import SplitMix64


union MinimizationError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid options, zero-based coordinate or zero-based objective call."""

    case bounds(Int)
    case tolerance()
    case budget()
    case score(Int)
    case shape()
    case component(Int)
    case overflow(Int)
    case rate()
    case momentum()


@fieldwise_init
struct BoundedMinimum(ImplicitlyCopyable):
    """Best observed point, value, evaluation count and bracket status."""

    var x: Float64
    var score: Float64
    var evaluations: Int
    var converged: Bool

    def _record(mut self, x: Float64, y: Float64) raises MinimizationError:
        if not isfinite(y):
            raise MinimizationError.score(self.evaluations)
        if self.evaluations == 0 or y < self.score:
            self.x = x
            self.score = y
        self.evaluations += 1


def _bounds(a: Float64, b: Float64, i: Int) raises MinimizationError:
    if a > b or not isfinite(b - a):
        raise MinimizationError.bounds(i)


def brent_minimum(
    objective: Some[def(Float64) -> Float64],
    lower: Float64,
    upper: Float64,
    *,
    tolerance: Float64 = 1e-8,
    max_evaluations: Int = 128,
) raises MinimizationError -> BoundedMinimum:
    """Minimize a finite unimodal function on a closed finite interval.

    Check bounds and finite width, positive absolute tolerance and positive
    budget. Evaluate endpoints first, lower then upper, within that budget.
    Ties retain the first sample. A false convergence flag means the budget
    was exhausted. O(evaluations) work besides callbacks and O(1) space.
    """
    _bounds(lower, upper, 0)
    if tolerance <= 0 or not isfinite(tolerance):
        raise MinimizationError.tolerance()
    if max_evaluations < 1:
        raise MinimizationError.budget()
    var result = BoundedMinimum(lower, 0, 0, False)
    result._record(lower, objective(lower))
    if lower == upper:
        result.converged = True
        return result
    if max_evaluations == 1:
        return result
    result._record(upper, objective(upper))
    var a = lower
    var b = upper
    if b - a <= tolerance or nextafter(a, b) == b:
        result.converged = True
        return result
    if max_evaluations == 2:
        return result
    comptime golden = Float64(0.38196601125010515)
    var x = a + golden * (b - a)
    x = max(nextafter(a, b), min(nextafter(b, a), x))
    var fx = objective(x)
    result._record(x, fx)
    var w = x
    var v = x
    var fw = fx
    var fv = fx
    var previous = Float64(0)
    var step = Float64(0)
    while True:
        var mid = a + (b - a) * 0.5
        var tol = max(
            Float64(5e-324),
            max(tolerance * 0.25, abs(x) * 4.440892098500626e-16),
        )
        # The rounding floor spans at least one ulp in both directions,
        # including a subnormal at zero. A larger bracket has room to move.
        if max(x - a, b - x) <= 2 * tol:
            result.converged = True
            return result
        if result.evaluations == max_evaluations:
            return result
        var fit = False
        if abs(previous) > tol:
            # Vertex of the quadratic through three distinct samples.
            var p = (x - v) * (fx - fw)
            var q = (x - w) * (fx - fv)
            var numerator = (x - v) * p - (x - w) * q
            var denominator = 2 * (q - p)
            if (
                denominator != 0
                and isfinite(denominator)
                and isfinite(numerator)
            ):
                var candidate = numerator / denominator
                if (
                    abs(candidate) < abs(previous) * 0.5
                    and a - x < candidate < b - x
                ):
                    fit = True
                    previous = step
                    step = candidate
                    if min(x + step - a, b - (x + step)) < 2 * tol:
                        step = tol if x < mid else -tol
        if not fit:
            previous = b - x if x < mid else a - x
            step = golden * previous
        var trial = x + step
        if abs(step) < tol:
            trial = x + tol if step > 0 else x - tol
        # Guarantee an interior point distinct from x even in the last ulp.
        if not a < trial < b or trial == x:
            trial = nextafter(x, b if b - x > x - a else a)
            if trial == a or trial == b:
                trial = nextafter(x, a if trial == b else b)
        var score = objective(trial)
        result._record(trial, score)
        if score <= fx:
            if trial > x:
                a = x
            else:
                b = x
            v = w
            fv = fw
            w = x
            fw = fx
            x = trial
            fx = score
        else:
            if trial > x:
                b = trial
            else:
                a = trial
            if score <= fw or w == x:
                v = w
                fv = fw
                w = trial
                fw = score
            elif score <= fv or v == x or v == w:
                v = trial
                fv = score


def _rate[w: Int](rate: Float64) raises MinimizationError:
    comptime assert w in (1, 2, 4, 8), "invalid minimization width"
    if not isfinite(rate) or rate <= 0:
        raise MinimizationError.rate()


def _step[
    w: Int, accelerated: Bool
](
    x: ImmSpan[Float64, _],
    g: ImmSpan[Float64, _],
    velocity: ImmSpan[Float64, _],
    rate: Float64,
    mu: Float64,
    mut y: List[Float64],
    mut speed: List[Float64],
) raises MinimizationError:
    for i in range(0, len(x), w):
        var a = _load_tail[w](x, i)
        var b = _load_tail[w](g, i)
        var change = rate * b
        var updated = a - change
        var v = SIMD[.float64, w](0)
        comptime if accelerated:
            var u = _load_tail[w](velocity, i)
            v = mu * u - change
            updated = a + ((1 + mu) * v - mu * u)
        if not (
            isfinite(a) & isfinite(b) & isfinite(updated) & isfinite(v)
        ).reduce_and():
            for j in range(min(w, len(x) - i)):
                if not isfinite(a[j]) or not isfinite(b[j]):
                    raise MinimizationError.component(i + j)
                if not isfinite(updated[j]) or not isfinite(v[j]):
                    raise MinimizationError.overflow(i + j)
        if len(x) - i >= w:
            # SAFETY: caller provides len(x) initialized elements in each
            # active destination. Both independent buffers are private here.
            y.unsafe_ptr().unsafe_store[width=w](i, updated)
            comptime if accelerated:
                speed.unsafe_ptr().unsafe_store[width=w](i, v)
        else:
            for j in range(len(x) - i):
                y[i + j] = updated[j]
                comptime if accelerated:
                    speed[i + j] = v[j]


def gradient_descent_step[
    width: Int = 1
](
    x: ImmSpan[Float64, _], gradient: ImmSpan[Float64, _], rate: Float64
) raises MinimizationError -> List[Float64]:
    """Return x-rate*gradient in a new list for a positive finite rate.

    Borrow equal nonempty spans, allowing overlap. Inputs and outputs
    must be finite. O(n) work and output, O(width) extra scratch.
    """
    if not x or len(x) != len(gradient):
        raise MinimizationError.shape()
    _rate[width](rate)
    var y = List[Float64](length=len(x), fill=0)
    var unused = List[Float64]()
    _step[width, False](x, gradient, x, rate, 0, y, unused)
    return y^


struct Nesterov[width: Int = 1](Copyable, Movable):
    """Own the lookahead position, velocity, learning rate and momentum.

    Updates use a supplied gradient at position(). Errors leave both
    vectors unchanged. Copies are independent. O(n) state, O(n) work
    and scratch per update excluding objective evaluation. Width 1/2/4/8.
    """

    var _x: List[Float64]
    var _v: List[Float64]
    var _rate_value: Float64
    var _mu: Float64

    def __init__(
        out self, initial: List[Float64], rate: Float64, momentum: Float64 = 0.9
    ) raises MinimizationError:
        """Copy a finite nonempty point with zero initial velocity."""
        if not initial:
            raise MinimizationError.shape()
        _rate[Self.width](rate)
        if not 0 <= momentum < 1:
            raise MinimizationError.momentum()
        for i in range(len(initial)):
            if not isfinite(initial[i]):
                raise MinimizationError.component(i)
        self._x = initial.copy()
        self._v = List[Float64](length=len(initial), fill=0)
        self._rate_value = rate
        self._mu = momentum

    def position(self) -> ImmSpan[Float64, origin_of(self._x[0])]:
        """Borrow the current lookahead point in O(1) until mutation."""
        return self._x[:]

    def velocity(self) -> ImmSpan[Float64, origin_of(self._v[0])]:
        """Borrow the current velocity in O(1) until mutation."""
        return self._v[:]

    def restart(mut self):
        """Clear momentum in O(n) without moving the current point."""
        for i in range(len(self._v)):
            self._v[i] = 0

    def step(mut self, gradient: ImmSpan[Float64, _]) raises MinimizationError:
        """Advance using a supplied gradient of the same dimension."""
        var n = len(self._x)
        if n != len(gradient):
            raise MinimizationError.shape()
        var y = List[Float64](length=n, fill=0)
        var speed = List[Float64](length=n, fill=0)
        _step[Self.width, True](
            self._x, gradient, self._v, self._rate_value, self._mu, y, speed
        )
        self._x = y^
        self._v = speed^

    def advance[
        O: DifferentiableObjective
    ](mut self, mut objective: O) raises -> Float64:
        """Evaluate once, apply the gradient and return the pre-step score."""
        var score, g = objective.evaluate(self._x)
        if not isfinite(score):
            raise MinimizationError.score(0)
        self.step(g)
        return score


@fieldwise_init
struct BoxMinimum(Copyable, Movable):
    """Owned best candidate, score and best score after each call."""

    var candidate: List[Float64]
    var score: Float64
    var history: List[Float64]


def random_search[
    O: ContinuousObjective
](
    mut objective: O,
    lower: ImmSpan[Float64, _],
    upper: ImmSpan[Float64, _],
    *,
    max_evaluations: Int,
    seed: UInt64,
) raises -> BoxMinimum:
    """Evaluate a deterministic sequence of points inside a finite box.

    Require equal nonzero dimension d, ordered finite bounds with finite
    widths and a positive budget b. Use one SplitMix64 word per coordinate,
    including fixed coordinates. Preserve the first minimum on ties.
    Reject nonfinite scores. Propagate objective errors. O(b*d) work plus
    callbacks, O(d+b) space. No references escape or global optimum implied.
    """
    var n = len(lower)
    if n == 0 or n != len(upper):
        raise MinimizationError.shape()
    if max_evaluations <= 0 or max_evaluations > Int.max // size_of[Float64]():
        raise MinimizationError.budget()
    for i in range(n):
        _bounds(lower[i], upper[i], i)
    var source = SplitMix64(seed)
    var trial = List[Float64](length=n, fill=0)
    var best = trial.copy()
    var minimum = Float64(0)
    var history = List[Float64](capacity=max_evaluations)
    for k in range(max_evaluations):
        for i in range(n):
            var u = Float64(source.next_word() >> 11) * (
                1.0 / 9007199254740992.0
            )
            var value = lower[i] + (upper[i] - lower[i]) * u
            trial[i] = max(lower[i], min(upper[i], value))
        var score = objective.evaluate(trial)
        if not isfinite(score):
            raise MinimizationError.score(k)
        if k == 0 or score < minimum:
            minimum = score
            for i in range(n):
                best[i] = trial[i]
        history.append(minimum)
    return BoxMinimum(best^, minimum, history^)
