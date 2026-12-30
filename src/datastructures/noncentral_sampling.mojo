"""Noncentral draws with explicit, ordered random engine consumption."""
from .random_engines import RandomWordEngine
from .random_sampler import RandomSampler
from .continuous_distribution import DistributionError
from .count_sampling import PoissonSampler
from .gamma_sampling import ChiSquaredSampler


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
