"""Bracket-preserving solvers for continuous functions of one real variable."""

from std.math import isfinite, nan, nextafter


enum RootError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid options or function values prevent a valid sign bracket."""

    case invalid_interval
    case invalid_tolerance
    case invalid_budget
    case nonfinite_value
    case no_sign_change


enum RootStatus(Equatable, ImplicitlyCopyable, Writable):
    """The bracket met its target, ran out of calls or has no interior float."""

    case converged
    case budget_exhausted
    case precision_exhausted


@fieldwise_init
struct RootBracket(ImplicitlyCopyable):
    """An owned closed interval, cached endpoint values and callback count.

    Unless an evaluated zero collapsed the interval, values at the two
    endpoints have opposite signs. A zero is a zero of the supplied
    floating-point function. Rounding can affect the underlying real root.
    """

    var lower: Float64
    var upper: Float64
    var lower_value: Float64
    var upper_value: Float64
    var evaluations: Int
    var status: RootStatus

    def estimate(self) -> Float64:
        """Return the endpoint of smaller absolute residual in O(1).

        Break ties toward the lower endpoint. No mutation or new evaluation.
        """
        return (
            self.lower if abs(self.lower_value)
            <= abs(self.upper_value) else self.upper
        )


def _validate_bracket(
    a: Float64, b: Float64, absolute: Float64, relative: Float64, budget: Int
) raises RootError:
    if not (isfinite(a) and isfinite(b) and a < b and isfinite(b - a)):
        raise RootError.invalid_interval
    if not (
        isfinite(absolute)
        and isfinite(relative)
        and absolute >= 0
        and relative >= 0
        and (absolute > 0 or relative > 0)
    ):
        raise RootError.invalid_tolerance
    if budget < 2:
        raise RootError.invalid_budget


@fieldwise_init
struct _Point(ImplicitlyCopyable):
    var x: Float64
    var y: Float64


def _checked_value(y: Float64) raises RootError -> Float64:
    if not isfinite(y):
        raise RootError.nonfinite_value
    return y


struct _Bracket(ImplicitlyCopyable):
    var left: _Point
    var right: _Point
    var calls: Int

    def __init__(out self, a: _Point, b: _Point) raises RootError:
        self.left = a
        self.right = b
        self.calls = 2
        if a.y == 0:
            self.right = a
        elif b.y == 0:
            self.left = b
        elif (a.y < 0) == (b.y < 0):
            raise RootError.no_sign_change

    def width(self) -> Float64:
        return self.right.x - self.left.x

    def tolerance(self, absolute: Float64, relative: Float64) -> Float64:
        return absolute + relative * max(abs(self.left.x), abs(self.right.x))

    def status(self, tolerance: Float64, budget: Int) -> Optional[RootStatus]:
        if self.width() <= tolerance:
            return RootStatus.converged
        if self.calls >= budget:
            return RootStatus.budget_exhausted
        return None

    def result(self, status: RootStatus) -> RootBracket:
        return RootBracket(
            self.left.x,
            self.right.x,
            self.left.y,
            self.right.y,
            self.calls,
            status,
        )

    def inside(self, x: Float64) -> Bool:
        return self.left.x < x < self.right.x

    def midpoint(self) -> Float64:
        return self.left.x + self.width() * 0.5

    def better_left(self) -> Bool:
        return abs(self.left.y) <= abs(self.right.y)

    def insert(mut self, point: _Point) -> _Point:
        # Return the discarded endpoint to callers that need sample history.
        self.calls += 1
        if point.y == 0:
            var old = self.left
            self.left = point
            self.right = point
            return old
        if (point.y < 0) == (self.left.y < 0):
            var old = self.left
            self.left = point
            return old
        var old = self.right
        self.right = point
        return old


def _secant(bracket: _Bracket) -> Float64:
    var left = abs(bracket.left.y)
    var right = abs(bracket.right.y)
    # Opposite signs imply positive weights. Form a ratio <= 1 to
    # avoid overflow of the sum or of a product with the bracket width.
    if left <= right:
        var ratio = left / right
        return bracket.left.x + bracket.width() * (ratio / (1 + ratio))
    var ratio = right / left
    return bracket.right.x - bracket.width() * (ratio / (1 + ratio))


def _quadratic(bracket: _Bracket, d: _Point, steps: Int) -> Float64:
    # Fit the three samples in a coordinate t with the bracket at 0 and 1.
    # Newton's interpolant is A + t (B + (t-1) C).
    var z = (d.x - bracket.left.x) / bracket.width()
    if not isfinite(z) or z == 0 or z == 1:
        return _secant(bracket)
    var scale = max(abs(bracket.left.y), max(abs(bracket.right.y), abs(d.y)))
    var a = bracket.left.y / scale
    var last = bracket.right.y / scale
    var b = last - a
    var c = ((d.y / scale - last) / (z - 1) - b) / z
    if not isfinite(c) or c == 0:
        return _secant(bracket)
    var t = Float64(0) if (c < 0) == (a < 0) else Float64(1)
    for _ in range(steps):
        var slope = b + c * (2 * t - 1)
        if slope == 0 or not isfinite(slope):
            return _secant(bracket)
        t -= (a + t * (b + c * (t - 1))) / slope
    if not (0 < t < 1):
        return _secant(bracket)
    return bracket.left.x + bracket.width() * t


def _inverse_cubic[
    width: Int
](bracket: _Bracket, d: _Point, e: _Point, steps: Int) -> Float64:
    # Interpolate x as a function of y at y=0. Subtract the left endpoint
    # before weighting so that a large common x offset cancels exactly.
    var a = bracket.left
    var b = bracket.right
    var scale = max(max(abs(a.y), abs(b.y)), max(abs(d.y), abs(e.y)))
    var y = SIMD[.float64, 4](a.y, b.y, d.y, e.y) / scale
    var weights = SIMD[.float64, 4](1)
    comptime for offset in range(0, 4, width):
        var current = y.slice[width, offset=offset]()
        var w = SIMD[.float64, width](1)
        comptime for j in range(1, 4):
            var rotated = y.shuffle[j, (j + 1) % 4, (j + 2) % 4, (j + 3) % 4]()
            var other = rotated.slice[width, offset=offset]()
            var denom = current - other
            if denom.eq(0).reduce_or():
                return _quadratic(bracket, d, steps)
            w *= -other / denom
        comptime for lane in range(width):
            weights[offset + lane] = w[lane]
    var dx = (
        (b.x - a.x) * weights[1]
        + (d.x - a.x) * weights[2]
        + (e.x - a.x) * weights[3]
    )
    var proposed = a.x + dx
    if not bracket.inside(proposed):
        return _quadratic(bracket, d, steps)
    return proposed


def toms748_solve[
    width: Int = 1
](
    f: Some[def(Float64) -> Float64],
    lower: Float64,
    upper: Float64,
    absolute: Float64 = 1e-12,
    relative: Float64 = 1e-12,
    max_evaluations: Int = 128,
) raises RootError -> RootBracket:
    """Apply Algorithm 748 on an ordered bracket of finite positive width.

    Require continuity, finite function values and an endpoint zero or
    opposite signs. Both tolerances must be finite and nonnegative with
    at least one positive. Stop at width <= absolute + relative*max(|x|)
    over the two endpoints. The budget includes both endpoints and must
    be at least two. Evaluate only strictly interior trial points.
    Borrow the callback only during the solve. Return an owned bracket
    even on exhaustion. Width 1, 2 or 4 groups interpolation weights.
    O(1) scratch and O(max_evaluations) work including bounded callbacks.
    """
    comptime assert (
        width == 1 or width == 2 or width == 4
    ), "inverse cubic width must be 1, 2 or 4"
    _validate_bracket(lower, upper, absolute, relative, max_evaluations)
    var a = _Point(lower, _checked_value(f(lower)))
    var b = _Point(upper, _checked_value(f(upper)))
    var bounds = _Bracket(a, b)
    var d = a
    var e = b
    var phase = 0
    var cycle_width = bounds.width()
    while True:
        var tol = bounds.tolerance(absolute, relative)
        if case .some(status) = bounds.status(tol, max_evaluations):
            return bounds.result(status)
        var x: Float64
        if phase == 0:
            x = _secant(bounds)
            phase = 1
        elif phase == 1:
            x = _quadratic(bounds, d, 2)
            phase = 2
        elif phase == 2 or phase == 3:
            if phase == 2:
                cycle_width = bounds.width()
            x = _inverse_cubic[width](bounds, d, e, phase)
            phase += 1
        elif phase == 4:
            var near = bounds.left.x if bounds.better_left() else bounds.right.x
            var delta = 2 * (_secant(bounds) - near)
            x = (
                near + delta if abs(delta)
                <= bounds.width() * 0.5 else bounds.midpoint()
            )
            phase = 5
        else:
            phase = 2
            if bounds.width() <= cycle_width * 0.5:
                continue
            x = bounds.midpoint()
        # A rounded interpolant can land on an endpoint even when the
        # nearest interior float closes the bracket. Test that neighbor
        # once. The periodic midpoint still bounds the cost of poor steps.
        if x == bounds.left.x:
            x = nextafter(x, bounds.right.x)
        elif x == bounds.right.x:
            x = nextafter(x, bounds.left.x)
        elif not bounds.inside(x):
            x = bounds.midpoint()
        if not bounds.inside(x):
            return bounds.result(RootStatus.precision_exhausted)
        e = d
        d = bounds.insert(_Point(x, _checked_value(f(x))))


trait RootStep:
    """A read-only derivative policy for safeguarded_root.

    A sample contains the function value and any local derivative data.
    value must recover the same finite function being solved. propose may
    return a nonfinite value when the step is unusable. Both operations
    must be pure and constant work for the solver's stated bounds.
    """

    comptime Sample: ImplicitlyCopyable & Deinitable

    @staticmethod
    def value(sample: Self.Sample) -> Float64:
        """Read f(x) from the callback result without another evaluation."""
        ...

    @staticmethod
    def propose(x: Float64, sample: Self.Sample) -> Float64:
        """Return a trial coordinate from one endpoint and its sample."""
        ...


struct NewtonStep(RootStep):
    """Use a callback returning (f, f')."""

    comptime Sample = Tuple[Float64, Float64]

    @staticmethod
    def value(sample: Self.Sample) -> Float64:
        return sample[0]

    @staticmethod
    def propose(x: Float64, sample: Self.Sample) -> Float64:
        """Take one Newton step in O(1), or signal a bad slope with NaN."""
        if sample[1] == 0 or not isfinite(sample[1]):
            return nan[DType.float64]()
        return x - sample[0] / sample[1]


struct HalleyStep(RootStep):
    """Use a callback returning (f, f', f'')."""

    comptime Sample = Tuple[Float64, Float64, Float64]

    @staticmethod
    def value(sample: Self.Sample) -> Float64:
        return sample[0]

    @staticmethod
    def propose(x: Float64, sample: Self.Sample) -> Float64:
        """Try Halley's correction, falling back to Newton in O(1).

        Reject a correction of magnitude at least one, or a nonfinite
        correction. A zero or nonfinite first derivative gives NaN.
        """
        if sample[1] == 0 or not isfinite(sample[1]):
            return nan[DType.float64]()
        var delta = sample[0] / sample[1]
        var correction = (0.5 * delta) * (sample[2] / sample[1])
        if abs(correction) < 1:
            delta /= 1 - correction
        return x - delta


def safeguarded_root[
    Step: RootStep
](
    f: Some[def(Float64) -> Step.Sample],
    lower: Float64,
    upper: Float64,
    absolute: Float64 = 1e-12,
    relative: Float64 = 1e-12,
    max_evaluations: Int = 128,
) raises RootError -> RootBracket:
    """Solve a continuous sign bracket with cached derivative samples.

    Supply (value, slope) for NewtonStep or (value, slope, curvature) for
    HalleyStep. Only function values must be finite. Use finite ordered
    endpoints with finite width and a zero endpoint or opposite signs.
    Absolute and relative tolerances must be finite, nonnegative and not
    both zero. Stop at width <= absolute + relative*max(|x|) over endpoints.
    Count both endpoints in the budget of at least two calls. Borrow f
    for the solve, returning an owned bracket even on exhaustion.
    O(1) scratch and O(max_evaluations) work plus callback costs.
    """
    _validate_bracket(lower, upper, absolute, relative, max_evaluations)
    var left = f(lower)
    var a = _Point(lower, _checked_value(Step.value(left)))
    var right = f(upper)
    var b = _Point(upper, _checked_value(Step.value(right)))
    var bounds = _Bracket(a, b)
    var target = bounds.width() * 0.5
    var attempts = 0
    while True:
        var tol = bounds.tolerance(absolute, relative)
        if case .some(status) = bounds.status(tol, max_evaluations):
            return bounds.result(status)
        var x = bounds.midpoint()
        if not bounds.inside(x):
            return bounds.result(RootStatus.precision_exhausted)
        if attempts < 3:
            var use_left = bounds.better_left()
            var near = bounds.left.x if use_left else bounds.right.x
            var far = bounds.right.x if use_left else bounds.left.x
            var trial = Step.propose(near, left if use_left else right)
            if trial == near:
                # A rounded-to-zero correction can leave a wide one-sided
                # bracket. Check the neighbor before resorting to bisection.
                trial = nextafter(near, far)
            if bounds.inside(trial):
                x = trial
        var sample = f(x)
        var y = _checked_value(Step.value(sample))
        var old = bounds.insert(_Point(x, y))
        if old.x < x:
            left = sample
        else:
            right = sample
        attempts += 1
        # Every cycle halves the initial width or ends in a bisection.
        if bounds.width() <= target or attempts == 4:
            target = bounds.width() * 0.5
            attempts = 0


def safeguarded_newton(
    f: Some[def(Float64) -> Tuple[Float64, Float64]],
    lower: Float64,
    upper: Float64,
    absolute: Float64 = 1e-12,
    relative: Float64 = 1e-12,
    max_evaluations: Int = 128,
) raises RootError -> RootBracket:
    """Solve with (f, f') samples using the safeguarded_root contract.

    Identical bounds, budget, borrowing, tolerances and failures to
    safeguarded_root[NewtonStep]. Bad slopes select midpoint steps.
    """
    return safeguarded_root[NewtonStep](
        f, lower, upper, absolute, relative, max_evaluations
    )
