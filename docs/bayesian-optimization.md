# Bayesian optimization

`bayesian_optimization` minimizes an expensive deterministic `ContinuousObjective`
with a scalar Float64 Gaussian process, ordinary expected improvement (EI), and
the existing synchronous DE/rand/1/bin acquisition optimizer. It is intended for
small observation sets and low-dimensional continuous boxes. Kernel parameters
remain fixed; there is no hyperparameter fitting, batch selection, noisy EI,
SIMD path, or claim of faster execution or guaranteed global convergence.

Run `pixi run example-bayesian-optimization` and `pixi run test-bayesian-optimization`.
All code and tests are native Mojo **1.1.0**; ignored reference directories are
unnecessary. Public symbols are exported from `datastructures`.

## Public contract

`GaussianProcess(points, values, dimension=D, ...)` owns a fitted snapshot of
n finite D-dimensional points and n finite observations. D must be positive;
empty training data is valid and predicts the prior. Unequal lengths, ragged
points, nonfinite data, invalid parameters, and overflowing storage sizes raise.
Input lists may be modified or destroyed afterward without changing the model.
Construction does not mutate inputs. Copy duplicates the model; move transfers
ownership. No operation exposes borrowed storage or invalidates caller views.

The kernel is `signal_variance * exp(-||x-x'||²/(2*length_scale²))`.
`length_scale=0.2` and `signal_variance=1` must be finite and strictly positive.
`prior_mean=0` is a finite fixed constant. `noise_variance=0` and `jitter=1e-10`
are nonnegative finite **variances**, added to the training diagonal; their sum
with signal variance must remain finite. Standalone GP coordinates are used as
supplied. The GP does not infer dimension, standardize observations, or fit its
parameters. Choose scales consistent with the data.

`predict(point)` accepts a finite D-vector and returns an owned `GPPrediction`
with `mean` and latent `variance`. Prediction variance excludes both observation
noise and jitter. Duplicate points are allowed when the regularized covariance
can be factored. With zero regularization, duplicates generally raise a
nonpositive-pivot error. A positive jitter that rounds away can still fail.
There are no automatic jitter retries. Nonfinite solve/prediction results raise;
negative variance within `1e-10*max(1,n)*signal_variance` is clamped to zero,
and more negative values raise. Very distant kernel values may underflow to
zero. These are floating-point calculations, not certified uncertainty bounds.

`expected_improvement(mean, variance, best_score, exploration=0)` returns
`E[max(best_score-exploration-Y,0)]`, for a normal Y with the supplied mean and
variance. All arguments must be finite; variance and exploration are nonnegative.
Zero variance returns deterministic improvement. Arithmetic overflow raises;
negative-tail cancellation/underflow can yield zero. This function neither
mutates inputs nor requires a model. It is ordinary minimization EI; using the
GP's noise option does not turn it into noise-aware Bayesian optimization.

`bayesian_optimization(objective, lower_bounds, upper_bounds, seed=...,
max_evaluations=..., ...)` reuses the generic `ContinuousObjective` trait.
The objective may mutate its own counters or recorder. Its returned score must
be finite; errors propagate immediately. Reproducibility requires scores that
depend only on the point and fixed objective data, the same seed/configuration,
and the same compiler and floating-point settings.

Bounds must have matching positive dimension, finite ordered endpoints, and
finite widths. Fixed coordinates are supported. Configuration is checked before
any expensive call, including GP settings and representable storage sizes.
Allocation exhaustion otherwise follows stdlib List behavior. Parameters:

| Parameter | Default | Meaning / constraint |
|---|---:|---|
| `seed` | required | Local UInt64 Philox seed; no global RNG state |
| `max_evaluations` | required | B expensive calls, at least initial_samples |
| `initial_samples` | 5 | Positive seeded uniform initial evaluations |
| `acquisition_evaluations` | 400 | A cheap EI evaluations per subsequent proposal, at least population |
| `acquisition_population` | 20 | P DE members, at least 4 |
| `length_scale`, `signal_variance`, `prior_mean`, `jitter` | as GP | Fixed GP parameters; objective noise is zero |
| `exploration` | 0 | Finite nonnegative improvement margin in score units |
| `target_score` | absent | Optional finite stopping score |

The optimizer maps each varying coordinate to [0,1]; fixed coordinates map to
zero and have fixed DE bounds. Kernel length scale is in these normalized units.
Scores remain in original units. It models the normalized coordinates of the
actual representable point passed to the objective, including rounding during
mapping. Each post-initialization iteration refits the GP, then minimizes
negative EI with DE's default mutation/crossover settings and a new local seed.
Only the selected point invokes the expensive objective. Acquisition evaluations
never consume the expensive-call budget. If all EI values round to zero, DE's
first-best tie rule still yields a bounded proposal.

Every expensive call counts, including initialization and repeated points.
There is no deduplication or forced resampling: finite precision, fixed boxes,
or acquisition search can repeat points. Positive default jitter permits such
observations in typical scales. A target is checked after every evaluation,
including initialization, and takes precedence over budget exhaustion. Strict
improvement updates the incumbent; equal scores preserve the first best.
Errors leave earlier objective side effects in place and return no partial result.

`BayesianOptimizationResult` owns `candidate`, `score`, `evaluations`, and
`termination` (`evaluation_budget` or `target_reached`). It recommends an
actually evaluated point, not a surrogate optimum. Inputs remain unchanged
except for the objective. Result fields are snapshots; caller edits need not
preserve their consistency. Copy costs O(D), move O(1), storage O(D).

## Invariants, correctness and bounds

CLRS, *Introduction to Algorithms*, fourth edition, Chapter 28 supplies the
matrix/linear-system foundation; Chapter 5 supplies randomized-algorithm
background. GP inference and EI are beyond CLRS's optimization curriculum;
see the pinned tutorial and reference provenance in [references](references.md#bayesian-optimization).

The lower triangular factor satisfies `L Lᵀ = K + (noise+jitter)I`, up to
roundoff. Each Cholesky entry subtracts contributions from already completed
columns; a diagonal pivot must be positive. Forward and backward substitution
solve for `alpha = (K + diagonal)^-1 * (values-prior_mean)` without explicitly
forming an inverse. Prediction uses `prior_mean + kᵀ alpha` and
`signal_variance - ||L^-1 k||²`. EI integrates positive improvement under that
normal predictive distribution; DE approximately maximizes that acquisition.
The incumbent invariant is the first minimum of all successful objective calls.
Neither numerical inference nor heuristic acquisition search proves global
optimality of the original objective.

For n training points, D dimensions, constant-cost Float64 arithmetic:

| Operation | Time | Owned / auxiliary memory |
|---|---|---|
| GP construction | O(1+n³+n²D) worst case | O(1+n²+nD) |
| GP copy / move | O(1+n²+nD) / O(1) | owning copy / transfer |
| Prediction | O(n²+nD+D) worst case | O(n+1) scratch; O(1) result |
| EI | O(1) | O(1) |
| One proposal after n observations | O(n³+n²D+A(n²+nD+D)) expected | O(n²+nD+PD) |

Construction visits each kernel pair in O(D), fills the triangular factor in
O(n³), and solves twice in O(n²). Prediction computes n kernels and one
triangular solve. Full refitting on every proposal gives an upper bound of
O(B⁴+DB³+A(B³+DB²+BD)) overhead for B expensive evaluations, plus their actual
cost. Retained observations, temporary model/factor and DE population use
O(B²+BD+PD) space. These bounds include owning copies; initial-only runs are
cheaper. DE's rejection-sampled integer draws give expected, not strict worst-case,
random-generation work. There is no runtime comparison or performance claim.

## Validation and overlap

Tests use closed-form one- and two-observation GP posteriors (a direct 2x2 inverse
independent of Cholesky), interpolation, repeated points, copy/move ownership,
empty priors, and EI numerical quadrature. Solver tests check deterministic
prefixes, budgets, bounds/fixed coordinates, incumbent scores, target precedence,
objective failures, invalid configuration before calls, and a seeded acquisition
improvement case. Numerical boundary cases cover nonfinite values and overflow.

Inspected Mojo 1.1.0 collection and algorithm exports have no GP or Bayesian
optimization solver. Reuse stdlib List, math exp/sqrt/erfc and the project's
Philox helper and DE; use no foreign runtime. No suitable Boost GP/BO counterpart
has been identified. External comparison is deferred; no alternate external
implementation has been introduced.
