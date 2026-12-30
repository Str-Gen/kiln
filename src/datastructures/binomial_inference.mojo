"""Exact binomial inference for a fixed number of independent trials."""

from std.math import isfinite
from .continuous_distribution import DistributionError
from .distributions import BinomialDistribution
from .incomplete_beta import ibeta_inv, ibetac_inv


def _probability(p: Float64) raises DistributionError:
    if not isfinite(p) or p < 0 or p > 1:
        raise DistributionError.invalid_probability


struct BinomialObservation(ImplicitlyCopyable):
    """Observed successes in trials sharing one success probability.

    Own the two counts with constant time and storage. All queries
    are read-only and use the exact binomial sampling law.
    """

    var _trials: Int
    var _successes: Int

    def __init__(
        out self, trials: Int, successes: Int
    ) raises DistributionError:
        """Require 0 <= successes <= trials <= BinomialDistribution.MAX_TRIALS.

        Invalid trial counts precede invalid success counts (invalid_rank).
        """
        if trials < 0 or trials > BinomialDistribution.MAX_TRIALS:
            raise DistributionError.invalid_trials
        if successes < 0 or successes > trials:
            raise DistributionError.invalid_rank
        self._trials = trials
        self._successes = successes

    def lower_bound(self, alpha: Float64) raises DistributionError -> Float64:
        """One-sided Clopper-Pearson lower limit at tail area alpha in [0,1].

        Return zero for zero successes, including no trials. Otherwise
        solve P(X >= successes) = alpha. Constant storage and at most
        513 bounded beta evaluations. Reject invalid probabilities
        and report failure to converge. No mutation.
        """
        _probability(alpha)
        var k = self._successes
        if not k:
            return 0
        try:
            return ibeta_inv(Float64(k), Float64(self._trials - k + 1), alpha)
        except:
            raise DistributionError.convergence_failure

    def upper_bound(self, alpha: Float64) raises DistributionError -> Float64:
        """One-sided Clopper-Pearson upper limit at tail area alpha in [0,1].

        Return one for all successes, including no trials. Otherwise
        solve P(X <= successes) = alpha. Same probability, convergence,
        storage and work bounds as lower_bound. No mutation.
        """
        _probability(alpha)
        var k = self._successes
        if k == self._trials:
            return 1
        try:
            return ibetac_inv(Float64(k + 1), Float64(self._trials - k), alpha)
        except:
            raise DistributionError.convergence_failure

    def confidence_interval(
        self, confidence: Float64 = 0.95
    ) raises DistributionError -> Tuple[Float64, Float64]:
        """Return the central Clopper-Pearson limits for confidence in [0,1].

        Use half the excluded probability in each tail. Confidence zero
        still uses the two median equations. No trials or confidence one
        gives (0, 1). Uses two bounded inversions at most, constant space
        and the same errors as lower_bound. No mutation.
        """
        _probability(confidence)
        var alpha = (1 - confidence) * 0.5
        return self.lower_bound(alpha), self.upper_bound(alpha)
