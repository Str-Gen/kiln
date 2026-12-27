# Objective minimization

## Bounded scalar objective

[Use Brent's method](../examples/brent_minimum.mojo) through
`brent_minimum(f, lower, upper, tolerance=1e-8, max_evaluations=128)`.
Supply a finite, nonraising function of one Float64. The interval is
closed, with finite width. Evaluate the lower endpoint first, then
the upper endpoint when distinct and affordable. Even a budget of
one returns an evaluated point. A singleton requires just one call.

`BoundedMinimum` holds `x`, `score`, `evaluations` and `converged`.
The best observed value includes the endpoints. Ties retain the first
point. Convergence describes the remaining bracket at the requested
absolute tolerance, subject to binary64 resolution. A false flag means
the budget stopped the search. Use a unimodal objective for a minimum
over the interval. Work is linear in calls and scratch is constant.

## Supplied gradients

[Update a point](../examples/gradient_descent.mojo) with
`gradient_descent_step[width](x, gradient, rate)`. The result is a
new list with x − rate·gradient. Inputs can overlap. Use equal
nonzero lengths, finite coordinates and a positive finite rate.
The operation costs O(n) work and output with O(width) scratch.

[Accelerate repeated steps](../examples/nesterov.mojo) with
`Nesterov[width](x, rate, momentum=0.9)`. Supply momentum in [0,1).
A state owns the lookahead point and velocity, initially zero.
`position()` and `velocity()` borrow these arrays until mutation.

- `step(g)` applies a supplied gradient at the current position.
- `advance(objective)` uses `DifferentiableObjective.evaluate` once,
  updates the state and returns the score before the step.
- `restart()` clears the velocity while retaining the current position.

Copies own independent arrays. A failed step preserves both arrays.
Objective side effects remain visible. Work and scratch per update
are O(n) plus the objective. Both update APIs support widths 1
(default), 2, 4 and 8.

## Finite box

[Try random search](../examples/random_search.mojo) with
`random_search(objective, lower, upper, max_evaluations=b, seed=s)`.
Supply a `ContinuousObjective` and ordered bounds with finite widths
in d positive dimensions. The result owns the first best `candidate`,
its `score` and a `history` of the best score after each call. Every
coordinate consumes one [SplitMix64](random-words.md) word, including
fixed coordinates. Each proposal uses the top 53 bits. A successful
run makes exactly b calls. Work is O(bd) plus calls, storage O(b+d).
The best sample carries no guarantee of global optimality.

## Failures

`MinimizationError` identifies invalid bounds, budget, tolerance,
rate, momentum or shape. A nonfinite component or arithmetic overflow
reports the first failing coordinate. A nonfinite score reports the
zero-based call, zero for one `advance`. Objective exceptions propagate.
Bounds, step options and shapes are checked before the corresponding
evaluation or update. No input references escape a search.

[Comparisons and measurements](e-series/review-wave56.md)
