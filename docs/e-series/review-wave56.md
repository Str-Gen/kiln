# E221–E224 · Objective minimization

[API](../objective-minimization.md) · [Panel](../references.md#boostmath-objective-minimization) · [Driver](../../benchmarks/objective_minimization.mojo)

## Method

The bounded search keeps an interior best point and two older points.
Use the vertex of their parabola when finite, strictly inside the
bracket and shorter than half the prior reference step. Otherwise
contract by a golden-section step. A move smaller than the rounding
threshold is enlarged or replaced by an adjacent representable point.
Each successful trial discards a side of the bracket. A separate
record keeps the best of every evaluation, including both endpoints
when the budget permits.

For rate r, momentum μ and supplied gradient g, compute velocity
v′ = μv − rg and update x by (1+μ)v′ − μv. Stage both vectors
before committing either one. Lanes act on independent coordinates.
The existing differentiable objective interface supplies gradients.
Box search reuses the continuous objective interface and clamps
roundoff to the specified box.

## Results

All 195,176 Boost comparisons and 179,296 independent checks passed.
Gradient updates and box histories agreed exactly. For 512 scalar
objectives compare the argument against the center clamped to the
interval. The largest errors in point and score were both below
1.35 × 10⁻⁹. Boost's largest position error was below 1.88 × 10⁻⁷.
Kiln evaluates the lower endpoint, so it can return −3 exactly when
Boost stops slightly inside the interval. Require the two positions
within 5 × 10⁻⁷ and bound score differences by the maximum absolute
slope between them times the position difference plus 10⁻¹³.
Check each reported score by evaluating its own point.

Native cases cover singleton and adjacent bounds, subnormal intervals,
ties, insufficient budgets, propagated exceptions, momentum restart,
the first invalid lane and unchanged state on overflow. Three compiler
probes reject invalid widths and access through a stale position view.

## Timing

Median microseconds over 4,099 scalar searches, coordinates per
gradient step or box trials, CPU 3 on AMD Threadripper PRO 9955WX.
Three runs, two warmups and seven timed batches per run. Contraction
disabled. Each checksum agreed over five lengths and both builds.

| Case | Boost | Width 1 | Width 2 | Width 4 | Width 8 |
|---|---:|---:|---:|---:|---:|
| Brent | 365.62 | 636.26 | — | — | — |
| Gradient | 0.52 | 6.68 | 2.10 | 1.45 | 0.98 |
| Nesterov | 0.98 | 12.22 | 4.51 | 3.91 | 3.08 |
| Box | 262.47 | 35.07 | — | — | — |

Boost led the scalar and gradient cases. Its update policies operate
directly on copies. Kiln checks finite arithmetic and stages the
momentum update. The box comparison includes Boost worker creation
and a complete query log. Kiln runs on the calling thread and retains
only best scores and the current best sample. These costs differ.
