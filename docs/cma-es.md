# CMA-ES

`cma_es[Objective: ContinuousObjective]` is a CPU scalar, positive-weight
(μ/μw, λ) CMA-ES minimizer in native Mojo 1.1.0. It adapts a **full** covariance
matrix, including off-diagonal correlations, with rank-one and rank-μ updates
and cumulative step-size adaptation. It complements bounded differential
evolution for unconstrained continuous objectives. There are no runtime foreign
dependencies, automatic restarts, negative/active covariance weights, bounds,
SIMD specialization, or global-optimum guarantees.

```mojo
from datastructures import ContinuousObjective, cma_es

@fieldwise_init
struct Sphere(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var total = Float64(0)
        for value in x:
            total += value * value
        return total

def main() raises:
    var objective = Sphere()
    var result = cma_es(
        objective, List[Float64]([3.0, -2.0]), sigma=1.0,
        seed=42, max_evaluations=4000, target_score=1e-12,
    )
    print(result.candidate, result.score, result.termination)
```

Run `pixi run example-cma-es` for a correlated parameter fit.

## Public contract

The borrowed initial mean must be nonempty and finite. Required `sigma` is a
finite positive initial standard deviation, `seed` is UInt64, and
`max_evaluations` is at least one. Optional `population_size` must be at least
two and defaults to `4 + floor(3 log(D))`; it may exceed the evaluation budget.
Optional `target_score` must be finite; optional `step_tolerance` must be finite
and positive. Dimensions and population storage products must fit Int byte
counts. All these checks precede the first objective call. Allocation exhaustion
is not converted to a solver termination.

`ContinuousObjective` is shared with differential evolution. Its `evaluate`
method borrows a Float64 List and may mutate objective state. The solver leaves
inputs unchanged and does not retain borrowed views. Deterministic objectives
should compute scores solely from the point and fixed objective data. Errors
propagate; NaN/infinite scores raise immediately. Returned results own their
candidate, independent of both input and objective buffers. Results support
O(D) deep copy/storage and O(1) moves; callers may edit their snapshot fields
without affecting the solver or other copies.

The initial mean is evaluated first and counts against the budget. Each
subsequent population is sampled from the same current distribution. Selection
is by ascending score, ties by original sample order. Strict improvement updates
the best-ever evaluated point; ties preserve the earlier best (including the
initial mean). This best archive is separate from non-elitist recombination.
The returned point is evaluated, not an unevaluated final distribution mean.

`CMAESResult` contains `candidate`, `score`, `evaluations`, `generations`, and
`termination`. Generations counts **fully evaluated offspring populations**, not
the initial mean or a partial population. A full last population counts even
when stopping before its adaptation. Target checks after each successful call
precede budget checks. A partial final population uses exactly the remaining
budget and never adapts. Termination is:

- `target_reached`: best score is at or below the supplied target.
- `evaluation_budget`: every allowed call has been used.
- `step_tolerance`: between populations, `sigma * max(sqrt(C_ii))` is at or below
  the supplied tolerance. This measures maximum coordinate standard deviation,
  not maximum principal-axis standard deviation or proof of convergence.

Tolerance is disabled by default. The initial call precedes its first check.
Target and budget take precedence over tolerance. No update or factorization is
performed after a target or budget stop. Runs with increasing budgets therefore
have identical evaluation prefixes up to any numerical failure or explicit stop.

## Invariants and numerical implementation

State starts with the input mean, identity covariance and zero evolution paths.
The best half of a complete population receives positive, normalized logarithmic
weights; their squared sum determines effective selection mass. Each adaptation
recombines steps relative to the **old** mean and sigma. The step-size path uses
the symmetric inverse covariance square root from that population's sampling
factorization. Covariance adaptation uses the rank-one path and weighted outer
products, with the path-length gate and its covariance correction. Positive
weights and positive retained covariance preserve positive definiteness in exact
arithmetic. Both triangles are assigned the same computed value, preserving
exact stored symmetry. The best archive invariant follows by induction over
successful finite evaluations.

Default rates and update equations are specified by the mathematical source in
[references](references.md#cma-es), using positive weights only. The mean learning
rate is one; weights are proportional to `log(mu+0.5)-log(rank)` for ranks 1..mu.
Step-size damping and expected Gaussian norm use the standard dimension-based
approximation. No source implementation is copied or used as a comparison.

Every population recomputes the eigensystem using a private scalar cyclic Jacobi
routine. It scales by the largest absolute matrix entry before rotating, stops
when scaled off-diagonal entries are at most 1e-15, skips entries at most 1e-16,
and caps work at 50 sweeps. Eigenvectors are columns; sampling uses `B diag(d) z`
and whitening uses `B diag(1/d) B^T`. Eigenvalues need not be sorted. This is an
internal helper, not a general-purpose public linear algebra API.

Nonfinite or collapsed covariance, nonconvergent factorization, and scaled
eigenvalues at or below 1e-14 raise. The eigenvalue cutoff deliberately limits
extreme conditioning; matrices near the cutoff can fail even though they are
mathematically positive definite. Sample/mean overflow and nonpositive or
nonfinite adapted sigma also raise, without calling the objective on a nonfinite
point. No jitter, hidden clipping, or covariance reset changes the algorithm.
Finite precision can make samples coincide with the mean; callers can supply
step tolerance or target criteria. Numerical breakdown raises rather than
returning a misleading success status, and objective mutations before an error
are not rolled back.

The existing local DE Philox adapter supplies uniforms in [0,1). Each normal
coordinate consumes two consecutive uniforms with Box–Muller
`sqrt(-2 log(1-u1))*cos(2*pi*u2)`; the sine partner is discarded. Draw order is
population member, then coordinate. The mean consumes no randomness. Repeatability
requires identical seed, inputs, objective, compiler, math library and FP
settings; cross-platform bitwise parity is not promised.

## Bounds and validation

For D coordinates and P population size, initialization is O(D²+P) and storage
is O(D²+PD). A full generation uses O(D³+PD²+P²) worst-case internal work:
50 capped Jacobi sweeps each visit O(D²) pairs with O(D) rotations; sampling and
rank-μ updates take O(PD²); stable insertion ranking takes O(P²). Whitening
costs O(D²). Add the actual objective costs. A partial final population has the
same upper bound and no adaptation; the budget-one path needs only O(D) work
and storage. These bounds describe this simple baseline, not lazy-factorization
CMA-ES implementations. There is no performance advantage claim.

CLRS fourth edition Chapter 5 provides the randomized-analysis foundation;
§2.1 supplies the insertion-sort invariant. CMA-ES itself is not a CLRS algorithm.
Mojo 1.1.0 owning List buffers and math/Philox primitives supply storage and scalar
operations; inspected collection/algorithm exports contain no CMA-ES solver or
dense symmetric eigensolver. External comparison is deferred because no
suitable Boost counterpart is identified.

`pixi run test-cma-es` covers budgets including one and partial populations,
exact seeded prefixes and first-population sampling, score-order invariance,
best/archive ownership, ties, target precedence, tolerance, invalid inputs,
objective exceptions, nonfinite results, covariance breakdown, analytic 1-D
updates exercising both path gates, analytic dense whitening/rank-μ updates,
and eigensystem reconstruction/orthogonality over dimensions 1..9 and scales
1e-200..1e200. Quality tests include shifted spheres in dimensions 1, 3, 8 and
four fixed seeds each on a rotated quadratic and Rosenbrock. These native
regressions establish neither global convergence nor a comparative ranking.
