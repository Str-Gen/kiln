"""Noncentral draws with explicit, ordered random engine consumption."""
from .random_engines import RandomWordEngine
from .random_sampler import RandomSampler
from .continuous_distribution import DistributionError
from .count_sampling import PoissonSampler
from .gamma_sampling import ChiSquaredSampler, FisherFSampler, BetaSampler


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
