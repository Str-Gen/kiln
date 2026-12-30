"""Noncentral draws with explicit, ordered random engine consumption."""
from std.collections import ImmSpan
from std.math import isfinite, sqrt
from ._binary_scale import _mul_div_magnitude
from .tail_sampling import StudentsTSampler
from .continuous_sampling import _normal_pairs
from .random_engines import RandomWordEngine
from .random_sampler import RandomSampler
from .continuous_distribution import DistributionError, _check_scale, _law_width
from .count_sampling import PoissonSampler
from .gamma_sampling import (
    ChiSquaredSampler,
    FisherFSampler,
    BetaSampler,
    _finite_draw,
)


def _mix_count(
    noncentrality: Float64,
) raises DistributionError -> PoissonSampler:
    # Validate before halving, including the smallest negative subnormal.
    if not (0 <= noncentrality <= 2199023255552.0):
        raise DistributionError.invalid_noncentrality
    return PoissonSampler(0.5 * noncentrality)


struct NoncentralChiSquaredSampler(ImplicitlyCopyable, RandomSampler):
    """Squared Gaussian length with squared shift in [0,2^41].

    Draw J ~ Poisson(noncentrality/2), then a central variate with
    df + 2J degrees. Expected O(1) time and constant space. Only the
    borrowed engine advances. Zero shift preserves the central stream.
    """

    comptime Output = Float64
    var _central: ChiSquaredSampler
    var _df: Float64
    var _count: PoissonSampler

    def __init__(
        out self, df: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check finite degrees with positive half, then squared shift."""
        self._central = ChiSquaredSampler(df)
        self._df = df
        self._count = _mix_count(noncentrality)

    def _component[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> ChiSquaredSampler:
        var j = self._count.sample(engine)
        if j == 0:
            return self._central
        return ChiSquaredSampler(self._df + 2 * Float64(j))

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return a nonnegative draw. Underflow may yield zero."""
        return self._component(engine).sample(engine)

    def sample_log[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Draw on the log scale, allowing negative infinity for tiny degrees.
        """
        return self._component(engine).sample_log(engine)


struct NoncentralFSampler(ImplicitlyCopyable, RandomSampler):
    """F ratio with a noncentral numerator and independent denominator.

    Expected O(1) work and constant storage. Consume the borrowed engine
    in Poisson, numerator, denominator order. Zero noncentrality preserves
    the central F stream.
    """

    comptime Output = Float64
    var _central: FisherFSampler
    var _count: PoissonSampler

    def __init__(
        out self, df1: Float64, df2: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check finite degrees with positive halves, then squared shift in [0,2^41].
        """
        self._central = FisherFSampler(df1, df2)
        self._count = _mix_count(noncentrality)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return the ratio. Underflow rounds to zero. Overflow raises."""
        var j = self._count.sample(engine)
        return self._central._ratio[False](engine, j)

    def sample_log[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return the natural log ratio, allowing infinite logs."""
        var j = self._count.sample(engine)
        return self._central._ratio[True](engine, j)


struct NoncentralBetaSampler(ImplicitlyCopyable, RandomSampler):
    """Beta shares with a noncentral first component.

    Expected O(1) work and constant storage. Consume the borrowed engine
    in Poisson, left gamma, right gamma order. At zero noncentrality
    this reproduces the central beta stream.
    """

    comptime Output = Float64
    var _central: BetaSampler
    var _count: PoissonSampler

    def __init__(
        out self, alpha: Float64, beta: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check positive finite shapes, then squared shift in [0,2^41]."""
        self._central = BetaSampler(alpha, beta)
        self._count = _mix_count(noncentrality)

    def sample_pair[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Tuple[Float64, Float64]:
        """Draw both shares in [0,1], evaluating the smaller one directly."""
        var j = self._count.sample(engine)
        return self._central._split(engine, j)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return the paired draw's first share, allowing rounded endpoints."""
        return self.sample_pair(engine)[0]


struct NoncentralTSampler(ImplicitlyCopyable, RandomSampler):
    """Student variates with a finite signed shift before rescaling.

    Expected O(1) work and constant storage. Draw the normal first,
    followed by an independent chi-square from the borrowed engine.
    A zero shift reproduces the central Student stream.
    """

    comptime Output = Float64
    var _central: StudentsTSampler
    var _delta: Float64

    def __init__(
        out self, df: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check finite degrees with positive half, then finite signed shift."""
        self._central = StudentsTSampler(df)
        if not isfinite(noncentrality):
            raise DistributionError.invalid_noncentrality
        self._delta = noncentrality

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Return (Z+shift)/sqrt(Y/df). Raise for result overflow."""
        var z = _normal_pairs[1](engine)[0]
        if self._delta != 0:
            z += self._delta
        return self._central._scale_draw(z, engine)

    def from_standard(
        self, z: Float64, chi_square: Float64
    ) raises DistributionError -> Float64:
        """Transform a finite normal and positive finite chi-square in O(1).

        No draws. Check the arguments in order and raise on result overflow.
        """
        if not isfinite(z):
            raise DistributionError.nonfinite_argument
        _check_scale(chi_square)
        var x = z + self._delta
        if isfinite(x):
            return self._central.from_standard(x, chi_square)
        # Like-signed large terms can overflow before division even when
        # the quotient fits. Halve first and absorb the factor into sqrt(df).
        var half = z * 0.5 + self._delta * 0.5
        var value = _finite_draw(
            _mul_div_magnitude(
                abs(half), 2 * sqrt(self._central._df), sqrt(chi_square)
            )
        )
        return -value if half < 0 else value

    def from_standards[
        width: Int = 4
    ](
        self, z: ImmSpan[Float64, _], chi_square: ImmSpan[Float64, _]
    ) raises DistributionError -> List[Float64]:
        """Transform equal-length borrowed spans in order, without draws.

        Return owned results, empty for empty inputs. Width 1, 2, 4 or 8.
        O(n) work and result space with O(width) temporary values.
        """
        _law_width[width]()
        if len(z) != len(chi_square):
            raise DistributionError.length_mismatch
        var out = List[Float64](length=len(z), fill=0)
        var i = 0
        while len(z) - i >= width:
            # Equal lengths and the full-group guard cover both loads
            # and the store. A valid group can only fail on overflow.
            var x = z.unsafe_ptr().unsafe_load[width=width](i) + self._delta
            var q = (
                chi_square.unsafe_ptr().unsafe_load[width=width](i)
                / self._central._df
            )
            if (isfinite(x) & isfinite(q) & q.ge(1e-300)).reduce_and():
                var values = x / sqrt(q)
                if not isfinite(values).reduce_and():
                    raise DistributionError.result_too_large
                out.unsafe_ptr().unsafe_store(i, values)
            else:
                for j in range(i, i + width):
                    out[j] = self.from_standard(z[j], chi_square[j])
            i += width
        for j in range(i, len(z)):
            out[j] = self.from_standard(z[j], chi_square[j])
        return out^
