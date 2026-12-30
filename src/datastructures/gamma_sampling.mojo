"""Independent gamma draws, bounded proportions and variance ratios."""
from std.math import isfinite, log
from ._gamma_sample import _GammaCore
from ._special import _wide_exp
from .continuous_distribution import (
    DistributionError,
    _check_shape,
    _check_scale,
)
from .inference_distributions import _half
from .continuous_sampling import _normal_pairs, _open_unit
from .random_sampler import RandomSampler
from .random_engines import RandomWordEngine


def _finite_draw(x: Float64) raises DistributionError -> Float64:
    if not isfinite(x):
        raise DistributionError.result_too_large
    return x


def _draw_exp(x: Float64) raises DistributionError -> Float64:
    if x < -746:
        return 0
    if x > 710:
        raise DistributionError.result_too_large
    return _finite_draw(_wide_exp[1](x))


@fieldwise_init
struct _Component(ImplicitlyCopyable):
    # Positive base times exp(adjustment / shape). Preserve the two
    # adjustment arguments until after cancellation in a ratio.
    var base: Float64
    var adjustment: Float64
    var shape: Float64

    def logarithm(self) -> Float64:
        return log(self.base) + self.adjustment / self.shape

    def difference(self, other: Self) -> Float64:
        # Form a common numerator with a factor <=1. Even when both
        # individual logarithms are -infinity the result can be finite.
        var extra: Float64
        if self.shape <= other.shape:
            extra = (
                self.adjustment - other.adjustment * (self.shape / other.shape)
            ) / self.shape
        else:
            extra = (
                self.adjustment * (other.shape / self.shape) - other.adjustment
            ) / other.shape
        return (log(self.base) - log(other.base)) + extra


struct _GammaVariate(ImplicitlyCopyable):
    var shape: Float64
    var core: _GammaCore

    def __init__(out self, shape: Float64):
        self.shape = shape
        self.core = _GammaCore(shape + 1 if shape < 1 else shape)

    def shifted(self, count: Int) -> Self:
        # A Poisson component adds whole units to the shape. Reuse
        # the cached proposal in the central component.
        if count == 0:
            return self
        return Self(self.shape + Float64(count))

    def draw[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> _Component:
        if self.shape == 1:
            return _Component(-log(_open_unit(engine)), 0, 1)
        var x = self.core.draw(engine)
        if self.shape < 1:
            return _Component(x, log(_open_unit(engine)), self.shape)
        return _Component(x, 0, self.shape)


struct GammaSampler(ImplicitlyCopyable, RandomSampler):
    """Gamma(shape, scale) with an explicit caller-owned stream.

    Expected O(1) work, constant storage and no cached stream state.
    Each rejection stage permits up to 256 normal proposals. The
    word source must supply independent uniform words in its range.
    """

    comptime Output = Float64
    var _kernel: _GammaVariate
    var _scale: Float64

    def __init__(
        out self, shape: Float64, scale: Float64 = 1
    ) raises DistributionError:
        """Own a finite positive shape and scale, checked in that order."""
        _check_shape(shape)
        _check_scale(scale)
        self._kernel = _GammaVariate(shape)
        self._scale = scale

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Draw a nonnegative value. Round underflow to zero and raise on overflow.
        """
        var x = self._kernel.draw(engine)
        if x.adjustment == 0:
            return _finite_draw(x.base * self._scale)
        return _draw_exp(x.logarithm() + log(self._scale))

    def sample_log[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Draw on the natural log scale, allowing negative infinity on log overflow.
        """
        return self._kernel.draw(engine).logarithm() + log(self._scale)


struct BetaSampler(ImplicitlyCopyable, RandomSampler):
    """Beta proportions with a directly evaluated complement.

    Two independent gamma components, expected O(1) work and
    constant space. Rounding can produce either endpoint. Only
    the borrowed random word stream advances.
    """

    comptime Output = Float64
    var _left: _GammaVariate
    var _right: _GammaVariate

    def __init__(
        out self, alpha: Float64 = 1, beta: Float64 = 1
    ) raises DistributionError:
        """Own two finite positive shapes. Default to the uniform law."""
        _check_shape(alpha)
        _check_shape(beta)
        self._left = _GammaVariate(alpha)
        self._right = _GammaVariate(beta)

    def sample_pair[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Tuple[Float64, Float64]:
        """Draw both shares from one split. Evaluate the smaller directly."""
        return self._split(engine, 0)

    def _split[
        E: RandomWordEngine
    ](self, mut engine: E, count: Int) raises DistributionError -> Tuple[
        Float64, Float64
    ]:
        var a = self._left.shifted(count).draw(engine)
        var b = self._right.draw(engine)
        var right_larger: Bool
        var ratio: Float64
        if a.adjustment == 0 and b.adjustment == 0:
            right_larger = a.base < b.base
            ratio = min(a.base, b.base) / max(a.base, b.base)
        else:
            var delta = a.difference(b)
            right_larger = delta < 0
            ratio = _draw_exp(-abs(delta))
        var major = 1 / (1 + ratio)
        var minor = ratio * major
        if right_larger:
            return minor, major
        return major, minor

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return the first share of a single paired draw."""
        return self.sample_pair(engine)[0]


struct ChiSquaredSampler(ImplicitlyCopyable, RandomSampler):
    """Chi-squared draws for positive real degrees of freedom.

    Sum independent normal squares for one to eight integer degrees.
    Otherwise sample a gamma with shape df/2 and scale two. Expected
    O(1) work, constant storage. Only the borrowed engine advances.
    """

    comptime Output = Float64
    var _count: Int
    var _gamma: GammaSampler

    def __init__(out self, df: Float64) raises DistributionError:
        """Own finite degrees with a positive representable half."""
        self._gamma = GammaSampler(_half(df), 2)
        self._count = 0
        if df <= 8 and df == Float64(Int(df)):
            self._count = Int(df)

    def _squares[E: RandomWordEngine](self, mut engine: E) -> Float64:
        # For each complete pair the angle cancels. Its squared
        # radius is -2 log(U), so no angle or trig call is needed.
        # Up to four midpoint factors have a product in [2^-212,1).
        # Combine them before the logarithm with no range loss.
        var total = Float64(0)
        if self._count >= 2:
            var product = _open_unit(engine)
            for _ in range(1, self._count // 2):
                product *= _open_unit(engine)
            total = -2 * log(product)
        if self._count % 2:
            var x = _normal_pairs[1](engine)[0]
            total += x * x
        return total

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return a nonnegative draw, allowing underflow to zero."""
        if self._count:
            return self._squares(engine)
        return self._gamma.sample(engine)

    def sample_log[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return a log draw, possibly negative infinity for extreme degrees."""
        if self._count:
            return log(self._squares(engine))
        return self._gamma.sample_log(engine)


struct FisherFSampler(ImplicitlyCopyable, RandomSampler):
    """A ratio of independently normalized chi-squared variates.

    Expected O(1) work and constant storage. Draw numerator first
    and denominator second from the same borrowed engine.
    """

    comptime Output = Float64
    var _first: _GammaVariate
    var _second: _GammaVariate
    var _shift: Float64

    def __init__(out self, df1: Float64, df2: Float64) raises DistributionError:
        """Own finite degrees with positive representable halves."""
        var a = _half(df1)
        var b = _half(df2)
        self._first = _GammaVariate(a)
        self._second = _GammaVariate(b)
        self._shift = log(b) - log(a)

    def _ratio[
        logarithmic: Bool, E: RandomWordEngine
    ](self, mut engine: E, count: Int) raises DistributionError -> Float64:
        var x = self._first.shifted(count).draw(engine)
        var y = self._second.draw(engine)
        if x.adjustment == 0 and y.adjustment == 0 and self._first.shape >= 1:
            # Even in a shifted component, scale by the original shapes.
            var a = x.base / self._first.shape
            var b = y.base / y.shape
            comptime if logarithmic:
                return log(a) - log(b)
            else:
                return _finite_draw(a / b)
        var z = x.difference(y) + self._shift
        comptime if logarithmic:
            return z
        else:
            return _draw_exp(z)

    def sample_log[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return the natural log ratio. The logarithm may itself overflow."""
        return self._ratio[True](engine, 0)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Draw a ratio, allowing zero on underflow and raising on overflow."""
        return self._ratio[False](engine, 0)
