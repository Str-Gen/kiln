"""Exact binomial inference for a fixed number of independent trials."""

from std.collections import ImmSpan
from std.math import isfinite, log, log1p
from .continuous_distribution import DistributionError
from .distributions import BinomialDistribution
from .incomplete_beta import _Beta, ibeta_inv, ibetac_inv
from ._inference import Alternative, _check_width
from ._special import _wide_exp
from ._probability import _load_tail, _Shape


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

    def p_value(
        self, p: Float64, alternative: Alternative = Alternative.two_sided
    ) raises DistributionError -> Float64:
        """Test the null probability p in [0,1] with inclusive binomial tails.

        Use P(X <= k) for less and P(X >= k) for greater. The default
        doubles the smaller tail and caps at one. Zero trials give one.
        Constant space, at most one bounded beta evaluation. No mutation.
        Raise invalid_probability or convergence_failure as for bounds.
        """
        _probability(p)
        return _NullTest[1](
            self._trials, self._successes, alternative
        ).evaluate(p)

    def p_values[
        width: Int = 1
    ](
        self,
        probabilities: ImmSpan[Float64, _],
        alternative: Alternative = Alternative.two_sided,
    ) raises DistributionError -> List[Float64]:
        """Test a borrowed sequence of null probabilities as in p_value.

        Width 1, 2, 4 or 8. Return a new list in input order, empty for
        empty input. No retention or mutation, including on failure.
        O(1+m) bounded evaluations for m probabilities and O(width)
        scratch besides the output. Reject invalid inputs before testing.
        """
        _check_width[width]()
        for i in range(0, len(probabilities), width):
            var p = _load_tail[width](probabilities, i)
            if not (p.ge(0) & p.le(1)).reduce_and():
                raise DistributionError.invalid_probability
        var result = List[Float64](capacity=len(probabilities))
        if not len(probabilities):
            return result^
        var test = _NullTest[width](self._trials, self._successes, alternative)
        for i in range(0, len(probabilities), width):
            var values = test.evaluate(_load_tail[width](probabilities, i))
            for j in range(min(width, len(probabilities) - i)):
                result.append(values[j])
        return result^


struct _NullTest[w: Int](ImplicitlyCopyable):
    # Reuse a single pair of beta shapes across the whole batch.
    comptime V = SIMD[.float64, Self.w]
    var _a: Float64
    var _b: Float64
    var _alternative: Alternative
    var _log_half_k: Float64
    var _terms: _Shape[Self.w]

    def __init__(out self, n: Int, k: Int, alternative: Alternative):
        self._alternative = alternative
        self._log_half_k = 0
        if not k or k == n:
            # One zero shape marks a closed-form boundary count.
            self._a = Float64(k)
            self._b = Float64(n - k)
            self._terms = {Self.V(0), Self.V(0), Self.V(0)}
            return
        var left = alternative == Alternative.less
        self._a = Float64(k + Int(left))
        self._b = Float64(n - k + Int(not left))
        if alternative == Alternative.two_sided:
            self._log_half_k = log(Float64(k) * 0.5)
        var s = _Beta.prepare[1](self._a, self._b)
        self._terms = {Self.V(s.scale), Self.V(s.left), Self.V(s.right)}

    def _boundary(self, p: Self.V) -> Self.V:
        var power: Self.V
        if self._a and self._alternative != Alternative.less:
            power = Self.V(self._a) * log(p)
        elif self._b and self._alternative != Alternative.greater:
            power = Self.V(self._b) * log1p(-p)
        else:
            return Self.V(1)
        if self._alternative == Alternative.two_sided:
            power += Self.V(0.69314718055994530942)
        return min(Self.V(1), _wide_exp[Self.w](power))

    def evaluate(self, p: Self.V) raises DistributionError -> Self.V:
        if not self._a or not self._b:
            return self._boundary(p)
        try:
            var tails = _Beta.evaluate[Self.w](
                Self.V(self._a), Self.V(self._b), p, 0, self._terms
            )
            var regularized, complement = tails.values()
            if self._alternative == Alternative.less:
                return complement
            if self._alternative == Alternative.greater:
                return regularized
            # Here the beta integral is P(X >= k) and its complement
            # is P(X < k). Double very small direct tails in log space
            # before rounding away any subnormal units.
            var ge = regularized * 2
            var lt = complement * 2
            var tiny = tails.direct.lt(-700)
            if tiny.reduce_or():
                var twice = _wide_exp[Self.w](
                    tails.direct + Self.V(0.69314718055994530942)
                )
                ge = (tiny & tails.lower).select(twice, ge)
                lt = (tiny & ~tails.lower).select(twice, lt)
            if ge.le(1).reduce_and():
                return ge
            # The density factor already computed is k*(1-p)*P(X=k).
            var edge = p.eq(0) | p.eq(1)
            var power = (
                tails.power
                - Self.V(self._log_half_k)
                - log1p(-edge.select(Self.V(0), p))
            )
            var mass2 = edge.select(Self.V(0), _wide_exp[Self.w](power))
            return min(Self.V(1), min(ge, lt + mass2))
        except:
            raise DistributionError.convergence_failure
