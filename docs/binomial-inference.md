# Exact binomial inference

[Source](../src/datastructures/binomial_inference.mojo) · [Binomial distribution](distributions.md) · [Reference procedure](references.md#boostmath-binomial-inference)

`BinomialObservation(trials=n, successes=k)` stores
two counts for n independent trials with the same
unknown probability p. Construction first requires
0 ≤ n ≤ `BinomialDistribution.MAX_TRIALS` (1,000,000)
and then 0 ≤ k ≤ n. The corresponding
`DistributionError` cases are `invalid_trials` and
`invalid_rank`. All probability arguments must be
finite and in [0,1] or raise `invalid_probability`,
even at count endpoints.

Construction and storage cost O(1). Scalar queries
are read-only and use constant space. Exact refers
to using the finite binomial sampling distribution.
The returned values are binary64 approximations.
Interior limits can round to endpoints. Inverse
beta calls use at most 513 bounded evaluations
each, with `convergence_failure` on failure.

## One-sided lower bound

`lower_bound(alpha)` returns a Clopper–Pearson
lower confidence limit at confidence 1−alpha.
Use 0.05 for a one-sided 95% limit. With no
successes, including zero trials, it is zero.
Otherwise solve Pₚ(X ≥ k) = alpha. Differentiating
the finite binomial sum cancels adjacent terms
and gives the density of Beta(k,n−k+1). Both
functions vanish at p = 0, so the tail equals
the regularized beta integral. It increases
strictly on (0,1). Its inverse is unique, with
zero and one for the respective endpoint areas.

## One-sided upper bound

`upper_bound(alpha)` has the same tail-area
convention, validation and work bound. With
no failures it returns one, including when n = 0.
Otherwise solve Pₚ(X ≤ k) = alpha. This tail
equals the complement of the beta integral with
shapes k+1 and n−k by the same telescoping
argument. It decreases from one to zero as p
increases. Invert the complement directly to
preserve small alpha. For k = 0 the solution is
1 − alpha^(1/n).

## Central interval

`confidence_interval(confidence=0.95)` returns
the lower and upper limits at tail area
(1−confidence)/2. It uses two bounded inversions
at most. Confidence one and zero trials both
give [0,1]. At confidence zero the limits still
solve the two median equations and can differ
because the distribution is discrete.

For fixed p, the outcomes whose lower limit
exceeds p form an upper set starting at some
success count j, if any. Their probability is
Pₚ(X ≥ j), at most the allocated tail area by
monotonicity in p. The analogous lower set
where the upper limit is below p has the same
bound. Adding these two probabilities proves
coverage of at least the requested level for
the mathematical procedure. Binary64 rounding
can affect comparisons at a boundary.

## Testing one or several null probabilities

`p_value(p, alternative=Alternative.two_sided)`
tests a null success probability. For `less`
use L = Pₚ(X ≤ k). For `greater` use G = Pₚ(X ≥ k).
For `two_sided` return min(1,2 min(L,G)). This
equal-tail convention includes the observed
outcome in both tails. A probability ordering
of the individual outcomes would define a
different test. Zero trials give one for all
alternatives. At p = 0 or 1 the distribution
is a point mass. Small probabilities may
underflow. Each call uses at most one bounded
incomplete beta evaluation.

`p_values[width](probabilities, alternative)`
borrows a span of null probabilities, checks
every input before computing, then returns a
new list in order. Neither success nor failure
changes the inputs or retains a reference.
Empty input gives an empty result. The same
probability and convergence errors apply as
for scalar calls. Prepare the shapes once and
broadcast the shared normalization to groups
of width 1 (default), 2, 4 or 8. Duplicate a
real argument in inactive lanes and emit only
the requested outputs. For m nulls this costs
O(1+m) time at the fixed evaluation limits
and O(width) auxiliary space besides m outputs.

For the two-sided test at an interior count, use
the regularized beta with shapes k and n−k+1.
This gives G and Pₚ(X < k). The density factor
already computed by the beta kernel equals

    p^k (1−p)^(n−k+1) / B(k,n−k+1)
        = k(1−p) Pₚ(X=k).

Thus adding the observed mass to the strict
lower tail gives L without another beta integral.
If G ≤ ½ throughout a group then L ≥ 1−G ≥ G
and the mass calculation can be omitted. Apply
the factor two before exponentiating tiny tails
and recovered masses. Handle p = 0 or 1 separately
in this identity. At boundary counts the only
nonconstant tail is a power, evaluated with log
or log1p. For example, with 1,075 failures at
p = ½, the two-sided probability is the smallest
positive binary64 value. Rounding the one-sided
probability before doubling would erase it.
