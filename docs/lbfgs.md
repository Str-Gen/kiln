# Unconstrained L-BFGS

`lbfgs(objective, initial, ...)` is a CPU scalar Float64 minimizer for smooth
objectives with user-supplied gradients. Import `DifferentiableObjective`,
`LBFGSResult`, and `lbfgs` from `datastructures`. Run
`pixi run example-lbfgs` for a complete quadratic example.

The objective implements
`evaluate(mut self, x: List[Float64]) raises -> Tuple[Float64, List[Float64]]`.
It returns the value and analytic gradient at the same borrowed point. Gradient
length must equal the input dimension. Stateful counters are supported, but
values/gradients must depend only on x and fixed problem data. There is no
finite-difference approximation or runtime foreign dependency. Bounds,
constraints, automatic differentiation and L-BFGS-B are future work.

## Inputs, ownership and termination

The initial vector must be nonempty and finite. Invalid options raise before
any callback. Callback errors and gradient shape violations always raise,
including during line search. The solver does not modify initial; the result
owns candidate and gradient snapshots without escaping references. Public
fields are editable, so callers are responsible for consistency after editing.
Result copies cost O(n); moves cost O(1).

| Keyword | Default | Contract |
|---|---:|---|
| `history_size` | 10 | Positive maximum number of correction pairs |
| `max_iterations` | 200 | Nonnegative limit on accepted steps |
| `max_evaluations` | 2000 | Positive limit on combined value/gradient calls, including initialization and rejected/non-finite calls |
| `max_line_search` | 40 | Positive limit on trial attempts per iteration; overflowed coordinates consume an attempt but no callback |
| `gradient_tolerance` | 1e-6 | Finite, nonnegative absolute infinity-norm tolerance |
| `c1`, `c2` | 1e-4, 0.9 | Finite `0 < c1 < c2 < 1` |
| `max_step` | 1e20 | Finite positive cap on line-search step length |

`LBFGSResult` contains `candidate`, `score`, `gradient`, `evaluations`,
`iterations`, and `termination`. The initial call always happens, even with
zero allowed iterations. Convergence is checked first, followed by the
iteration limit, then evaluation limit, at each accepted iterate. A line-search
failure on its final allowed trial can take precedence over an evaluation
budget reached by that trial. The result preserves the last accepted iterate;
rejected trials never replace it, even when their score is lower.

| Termination | Meaning |
|---|---|
| `converged` | Finite gradient has infinity norm at most tolerance |
| `iteration_budget` | Accepted-step limit reached |
| `evaluation_budget` | Another callback would exceed the total call limit |
| `non_finite_initial` | Initial value or gradient is non-finite; the result contains that initial evaluation |
| `line_search_failed` | No strong-Wolfe step within trial budget/cap, or bracket cannot progress |
| `stalled` | Trial coordinates round to the current iterate |
| `numerical_error` | A finite negative directional derivative cannot be obtained even after a steepest-descent restart |

Only `converged` is success. It certifies the supplied gradient tolerance, not
a global minimum, a positive Hessian, or correctness of a supplied gradient.
No tolerance on function change silently turns stagnation into success.

## Algorithm and invariants

CLRS fourth edition §§2.1 and 3.1 provide the starting framework for loop
invariants and asymptotic analysis; L-BFGS is not presented as a CLRS algorithm.
Numerical background is Nocedal and Wright, *Numerical Optimization*, second
edition (2006), §§3.1, 3.5 and 7.2; see [reference provenance](references.md#l-bfgs).

History contains at most m accepted pairs `s = x_new-x`, `y = g_new-g`,
with positive finite `s·y`, `y·y`, reciprocal curvature and diagonal scale.
The two-loop recursion applies the inverse BFGS updates to g, newest-to-oldest
then oldest-to-newest, with initial scaling `(s·y)/(y·y)` from the newest pair
(or identity without history). It negates the product to obtain a direction.
Positive curvature preserves positive definiteness in exact arithmetic. Unsafe
pairs are skipped. A non-finite or non-descent direction clears history and
restarts with `-g`; failure of that restart returns `numerical_error`.

Line search starts at `min(1,max_step)` and doubles while decrease is sufficient
but the derivative remains too negative. A failed decrease test, non-finite
trial, or nonnegative derivative creates an upper bracket. Bisection then
shrinks the interval; its lower endpoint has sufficient decrease and negative
derivative. Only steps satisfying both computed Float64 tests are accepted:

- `f(x+a*p) <= f(x) + c1*a*(g·p)` (Armijo).
- `abs(g_new·p) <= c2*abs(g·p)` (strong curvature).

All stored accepted coordinates, values and gradients are finite. Dot products
use ordinary scalar Float64 accumulation; extreme scaling can overflow or
underflow and cause a reported failure or skipped update. Non-finite trials
shrink the bracket rather than being accepted. User exceptions propagate
because they may represent programming errors. This is a bounded bisection
search, not an implementation of cubic-interpolation or More–Thuente search.
For smooth well-scaled functions it handles both excessively short and long
steps; finite budgets and domain discontinuities may still prevent a step.

## Bounds, overlap and validation

For n dimensions, m history capacity and L trial attempts, direction and
history work take O(mn), each trial O(n) plus callback work. An iteration takes
O((m+L)n + sum(callback costs)); total work for I attempted iterations is
O(n + I(m+L)n + sum(callback costs)). Storage is O(mn+n), excluding objective
storage. Removing the oldest pair shifts O(m) owning List handles, within the
stated bound; no dense n-by-n Hessian is stored. These are algorithmic bounds,
not convergence-rate or elapsed-time claims.

Inspected Mojo 1.1.0 List supplies safe owned vector/history storage. Its
collections and algorithm exports do not supply an L-BFGS optimizer. No suitable
Boost counterpart has been identified, so external comparison is deferred.
No comparative performance claim is made.

`pixi run test-lbfgs` covers an independent dense inverse-BFGS matrix oracle,
analytic diagonal quadratic optima across dimensions/history sizes, Rosenbrock,
explicit Wolfe inequalities after expansion/bisection, owned-copy isolation,
finite-domain recovery, invalid arguments, malformed gradients, callback
exceptions, NaN/Inf, counters, budget boundaries and failure preservation.
The test and example tasks disable FP contraction for repeatable checks.
Native tests need no ignored source checkout. `pixi run test` includes this
suite; the exact compiler pin and lockfile remain unchanged.
