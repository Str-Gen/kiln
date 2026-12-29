"""Direct probability tails and bracketed inversion on positive support."""

from std.collections import ImmSpan
from std.math import abs, exp, expm1, inf, isfinite, log, log1p
from std.memory import bitcast
from std.sys import size_of
from ._special import SpecialFunctionError, _special_width, _wide_exp


@fieldwise_init
struct ProbabilityTails(ImplicitlyCopyable):
    """Owned lower and upper probabilities. Either can round to zero."""

    var lower: Float64
    var upper: Float64


@fieldwise_init
struct _TailGroup[w: Int](ImplicitlyCopyable):
    # Log of the directly evaluated side and the log of the density
    # times x (gamma) or x*(1-x) (beta), for the inverse derivative.
    var direct: SIMD[.float64, Self.w]
    var lower: SIMD[.bool, Self.w]
    var power: SIMD[.float64, Self.w]

    def log_side(self, lower: SIMD[.bool, Self.w]) -> SIMD[.float64, Self.w]:
        var same = ~(self.lower ^ lower)
        if same.reduce_and():
            return self.direct
        var other = log(-expm1(self.direct))
        var far = self.direct.lt(-0.75)
        if far.reduce_or():
            other = far.select(log1p(-_wide_exp[Self.w](self.direct)), other)
        return same.select(self.direct, other)

    def values(self) -> Tuple[SIMD[.float64, Self.w], SIMD[.float64, Self.w]]:
        comptime V = SIMD[.float64, Self.w]
        var direct = _wide_exp[Self.w](self.direct)
        var rest = V(1) - direct
        var near = self.direct.gt(-0.25)
        if near.reduce_or():
            rest = near.select(-expm1(self.direct), rest)
            direct = near.select(V(1) - rest, direct)
        return self.lower.select(direct, rest), self.lower.select(rest, direct)


@fieldwise_init
struct _Shape[w: Int](ImplicitlyCopyable):
    # Constant terms for one batch of shapes, reused across inverse
    # steps. The endpoint terms follow a reflection of the arguments.
    var scale: SIMD[.float64, Self.w]
    var left: SIMD[.float64, Self.w]
    var right: SIMD[.float64, Self.w]


trait _TailLaw:
    comptime unit: Bool

    @staticmethod
    def prepare[
        w: Int
    ](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> _Shape[w]:
        ...

    @staticmethod
    def evaluate[
        w: Int
    ](
        a: SIMD[.float64, w],
        b: SIMD[.float64, w],
        x: SIMD[.float64, w],
        base: Int,
        prepared: _Shape[w],
    ) raises SpecialFunctionError -> _TailGroup[w]:
        ...

    @staticmethod
    def closed[
        w: Int, upper: Bool
    ](
        a: SIMD[.float64, w], b: SIMD[.float64, w], p: SIMD[.float64, w]
    ) -> Tuple[SIMD[.bool, w], SIMD[.float64, w]]:
        ...

    @staticmethod
    def estimate[
        w: Int
    ](
        a: SIMD[.float64, w],
        b: SIMD[.float64, w],
        p: SIMD[.float64, w],
        lower: SIMD[.bool, w],
        prepared: _Shape[w],
    ) -> SIMD[.float64, w]:
        ...


def _validate[
    K: _TailLaw, w: Int, inverse: Bool
](
    a: SIMD[.float64, w], b: SIMD[.float64, w], x: SIMD[.float64, w], base: Int
) raises SpecialFunctionError:
    var finite = isfinite(a) & isfinite(x)
    var valid = a.gt(0) & x.ge(0)
    comptime if K.unit:
        finite &= isfinite(b)
        valid &= b.gt(0)
    comptime if K.unit or inverse:
        valid &= x.le(1)
    if (valid & finite).reduce_and():
        return
    for j in range(w):
        if not finite[j]:
            raise SpecialFunctionError.nonfinite_argument(base + j)
        if not valid[j]:
            raise SpecialFunctionError.domain(base + j)


@inline(.always)
def _load_tail[
    w: Int, dtype: DType = .float64
](values: ImmSpan[Scalar[dtype], _], i: Int) -> SIMD[dtype, w]:
    if len(values) - i >= w:
        # SAFETY: i is a live index with w elements available.
        return values.unsafe_ptr().unsafe_load[width=w](i)
    # Pad the last group with its first real lane. No synthetic domain.
    var r = SIMD[dtype, w](values[i])
    for j in range(1, len(values) - i):
        r[j] = values[i + j]
    return r


def _check_shapes[
    nbytes: Int
](a: Int, b: Int, x: Int) raises SpecialFunctionError:
    if a != b or b != x:
        raise SpecialFunctionError.length_mismatch()
    if x > Int.max // nbytes:
        raise SpecialFunctionError.overflow(Int.max // nbytes)


def _tails[
    K: _TailLaw
](
    a: Float64, b: Float64, x: Float64
) raises SpecialFunctionError -> ProbabilityTails:
    _validate[K, 1, False](a, b, x, 0)
    var (left, right) = K.evaluate[1](a, b, x, 0, K.prepare[1](a, b)).values()
    return {left, right}


def _tails_many[
    K: _TailLaw, w: Int
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], x: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[ProbabilityTails]:
    _special_width[w]()
    _check_shapes[size_of[ProbabilityTails]()](len(a), len(b), len(x))
    var result = List[ProbabilityTails](capacity=len(x))
    for i in range(0, len(x), w):
        var u = _load_tail[w](a, i)
        var v = u
        comptime if K.unit:
            v = _load_tail[w](b, i)
        var z = _load_tail[w](x, i)
        _validate[K, w, False](u, v, z, i)
        var (left, right) = K.evaluate[w](
            u, v, z, i, K.prepare[w](u, v)
        ).values()
        for j in range(min(w, len(x) - i)):
            result.append(ProbabilityTails(left[j], right[j]))
    return result^


def _log_deviation[w: Int](d: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # (d-log1p(d))/d**2 on |d| <= 1/4, including d=0.
    comptime V = SIMD[.float64, w]
    var h = V(Float64(1) / 30)
    comptime for j in range(29, 1, -1):
        h = h.fma(-d, V(Float64(1) / Float64(j)))
    return h


def _normal_seed[w: Int](p: SIMD[.float64, w]) -> SIMD[.float64, w]:
    return _normal_log_seed[w](log(p))


def _normal_log_seed[w: Int](log_p: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # First asymptotic correction to sqrt(-2 log p), 0<p<=1/2.
    from std.math import sqrt

    var t = sqrt(-2 * log_p)
    return t - (log(t) + Float64(0.91893853320467274178)) / t


def _failed[
    w: Int
](active: SIMD[.bool, w], base: Int) raises SpecialFunctionError:
    for j in range(w):
        if active[j]:
            raise SpecialFunctionError.convergence_failure(base + j)


def _inverse[
    K: _TailLaw, w: Int, upper: Bool
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    prob: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    var (value, _) = _inverse_parts[K, w, upper, False](a, b, prob, base)
    return value


def _inverse_parts[
    K: _TailLaw, w: Int, upper: Bool, both: Bool
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    prob: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    # Bracket a smaller tail in x. Work with log probabilities and
    # their derivatives in log x or logit x. Only accept interior
    # proposals. Every eighth unsuccessful pass bisects the interval
    # of nonnegative binary64 bit patterns, bounding the total work.
    comptime V = SIMD[.float64, w]
    _validate[K, w, True](a, b, prob, base)
    var lower = prob.gt(0.5) if upper else prob.le(0.5)
    var active = prob.gt(0) & prob.lt(1)
    var lo = V(0)
    var hi = V(1)
    var limit = hi
    comptime if not K.unit:
        limit = V(inf[.float64]())
        hi = min(a * 2 + 2048, V(Float64.max_finite))
    var result = lower.select(V(0), limit)
    var (exact, values) = K.closed[w, upper](a, b, active.select(prob, V(0.5)))
    result = (active & exact).select(values, result)
    # Student and F quantiles need both beta coordinates, including
    # one too small to recover by subtraction after rounding the other.
    var complement = V(0)
    comptime if both:
        comptime assert K.unit
        complement = lower.select(V(1), V(0))
        if (active & exact).reduce_or():
            var (_, opposite) = K.closed[w, not upper](
                b, a, active.select(prob, V(0.5))
            )
            complement = (active & exact).select(opposite, complement)
    active &= ~exact
    if not active.reduce_or():
        return result, complement
    var p = active.select(min(prob, V(1) - prob), V(0.25))
    var target = log(p)
    var prepared = K.prepare[w](a, b)
    var flip = SIMD[.bool, w](fill=False)
    var first = a
    var second = b
    comptime if K.unit:
        # Solve for the smaller coordinate. This also distinguishes
        # quantiles on either side of the midpoint below one.
        flip = ~lower
        var uncertain = (lower & a.gt(b)) | (~lower & b.gt(a))
        if (active & uncertain).reduce_or():
            var center = K.evaluate[w](a, b, V(0.5), base, prepared).log_side(
                lower
            )
            flip = uncertain.select(
                lower.select(center.lt(target), center.gt(target)), flip
            )
        first = flip.select(b, a)
        second = flip.select(a, b)
        var left_norm = prepared.left
        prepared.left = flip.select(prepared.right, left_norm)
        prepared.right = flip.select(left_norm, prepared.right)
        lower ^= flip
        hi = V(0.5)
    var guess = K.estimate[w](first, second, p, lower, prepared)
    var tiny = V(Float64(5e-324))
    var x = max(tiny, min(guess, hi))
    for iteration in range(512):
        var group = K.evaluate[w](first, second, x, base, prepared)
        var value = group.log_side(lower)
        var error = value - target
        var too_low = ~(error.lt(0) ^ lower)
        lo = (active & too_low).select(x, lo)
        hi = (active & ~too_low).select(x, hi)
        var left = bitcast[.uint64, w](lo)
        var gap = bitcast[.uint64, w](hi) - left
        var last = gap.le(1)
        var step = lower.select(error, -error) * _wide_exp[w](
            value - group.power
        )
        var slope = first - x
        comptime if K.unit:
            slope = first * (V(1) - x) - second * x
        var correction = 1 - 0.5 * (slope * step - error)
        var use = correction.ge(0.5) & correction.le(1.5)
        step = use.select(step / correction, step)
        var near = abs(step).lt(12.0)
        var change = expm1(-near.select(step, V(0)))
        comptime if K.unit:
            change *= (V(1) - x) / (x.fma(change, V(1)))
        var next_x = x.fma(change, x)
        # A step at the noise floor can oscillate by a few ulps and
        # trigger a forced bisection far from an already accurate root.
        # Apply the final correction within the bracket. In log x and
        # logit x a small absolute step bounds the relative change in x.
        var settled = abs(step).le(Float64(1) / (1 << 49))
        var done = last | settled | error.eq(0) | (near & x.eq(next_x))
        var answer = ((last | settled) & near).select(
            max(lo, min(hi, next_x)), x
        )
        var at_zero = active & last & lo.eq(0)
        if at_zero.reduce_or():
            # F(x) is proportional to x^a to first order at zero.
            # Compare at half the least positive quantum in log space.
            var log_f = group.log_side(SIMD[.bool, w](fill=True))
            var desired = lower.select(target, log1p(-p))
            var half = log_f - first * Float64(0.69314718055994530942)
            answer = at_zero.select(half.ge(desired).select(V(0), tiny), answer)
        comptime if K.unit:
            comptime if both:
                complement = (active & done).select(
                    flip.select(answer, V(1) - answer), complement
                )
            answer = flip.select(V(1) - answer, answer)
        result = (active & done).select(answer, result)
        active &= ~done
        if not active.reduce_or():
            return result, complement
        var midpoint = bitcast[.float64, w](left + (gap >> 1))
        var ok = near & next_x.gt(lo) & next_x.lt(hi)
        if iteration % 8 == 7:
            next_x = midpoint
        else:
            next_x = ok.select(next_x, midpoint)
        x = active.select(next_x, x)
    _failed[w](active, base)
    return result, complement


def _inverse_many[
    K: _TailLaw, w: Int, upper: Bool
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], prob: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    _special_width[w]()
    _check_shapes[size_of[Float64]()](len(a), len(b), len(prob))
    var result = List[Float64](length=len(prob), fill=0)
    for i in range(0, len(prob), w):
        var u = _load_tail[w](a, i)
        var v = u
        comptime if K.unit:
            v = _load_tail[w](b, i)
        var xs = _inverse[K, w, upper](u, v, _load_tail[w](prob, i), i)
        if len(prob) - i >= w:
            # SAFETY: the complete output group is live and in bounds.
            result.unsafe_ptr().unsafe_store[width=w](i, xs)
        else:
            for j in range(len(prob) - i):
                result[i + j] = xs[j]
    return result^


def _mills[w: Int](z: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Phi(-z) / phi(z) for z>=8. Backward evaluation of the
    # half-normal Laplace integral continued fraction.
    comptime V = SIMD[.float64, w]
    var ratio = V(0)
    for k in range(20, 0, -1):
        ratio = V(Float64(k)) / (z + ratio)
    return V(1) / (z + ratio)
