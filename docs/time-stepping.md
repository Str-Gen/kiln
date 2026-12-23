# Time stepping

Run [the example](../examples/time_stepping.mojo) and [the tests](../tests/test_time_stepping.mojo)
with `pixi run example-time-stepping` and `pixi run test-time-stepping`.
The [native implementation](../src/datastructures/time_stepping.mojo)
uses pinned List, Span, scalar math and explicit fused operations.
The pinned collections, algorithm and math modules have no corresponding
ODE solver. Use binary64 with gradual underflow, round to nearest
with ties to even and `--fp-mode contract=off`. Errors use `StepError`.

Each system callback takes a clock, a borrowed read-only List of n
components and a mutable List of n outputs. Fill every slot with
a finite derivative without resizing. The solver poisons those slots
with NaNs before each call and checks the length and values afterward.
Missing outputs, nonfinite derivatives or a changed length report
`invalid_derivative(stage)`, counting from one. The solver never
retains a callback. Its effects persist on failure. Derivative reuse
requires a deterministic law with unchanged parameters. On changing
the law, omit the reuse option. All solver copies are independent,
costing O(n) time and space. Moves take O(1). Read-only spans expire
on mutation, movement or destruction of their owner.

The [driver](../benchmarks/time_stepping.mojo) follows the [standalone
protocol](horizon.md#verification-method). Report median time in ns
(MAD) over seven batches after two warmup batches on CPU 3. Validate
complete fixtures before timing. Checksum comparisons supplement
[separate numerical traces](references.md#c53--embedded-trials).
The methods target smooth systems. There is no stiffness detection,
event location or rigorous global error bound.

## C53 · Embedded Runge–Kutta trial

`Dopri5(t,y)` copies a finite clock and nonempty finite vector. It
prepares ten n-element lists, 80n payload bytes. Construction costs
O(n). The state dimension, clock and state span are constant-time
queries via `len`, `time()` and `state()`. A call to
`trial(system,step)` removes any pending trial, requires a finite
nonzero signed step, forms the rounded endpoint and uses its
representable difference h from the current clock. Reject overflow
and endpoints that round back to t. At large t, h can differ from
the nominal step and intermediate times can coincide.

Stage i evaluates the system at t+cᵢh and y+hΣ aᵢⱼ kⱼ for j<i.
The first stage uses the accepted point. Here are the remaining
rows, with the coefficient of k₁ implicit as cᵢ minus the sum of
the entries shown. Accumulating differences kⱼ−k₁ makes the error
estimate exactly zero on a finite constant field.

| i | cᵢ | From k₂ through the preceding stage |
|---:|---:|---|
| 2 | 1/5 | empty |
| 3 | 3/10 | 9/40 |
| 4 | 4/5 | −56/15, 32/9 |
| 5 | 8/9 | −25360/2187, 64448/6561, −212/729 |
| 6 | 1 | −355/33, 46732/5247, 49/176, −5103/18656 |
| 7 | 1 | 0, 500/1113, 125/192, −2187/6784, 11/84 |

The point used to evaluate k₇ is the fifth-order candidate. The
fourth-order weights for k₁…k₇ are 5179/57600, 0, 7571/16695,
393/640, −92097/339200, 187/2100, 1/40. Take h times the weighted
difference directly. The signed result estimates the fifth minus
fourth order solution. It may underflow or suffer cancellation.
Reject nonfinite intermediate states, derivative outputs or final
estimates. Even a finite exact result may involve overflowing
derivative differences. Rescale the problem in that case.

`trial_time()`, `trial_state()` and `estimate()` require a successful
pending trial and return its clock and borrowed spans in O(1).
The accepted clock and state stay untouched. `accept()` requires
a pending trial and swaps the candidate and final slope into the
accepted and initial slots in O(1). The next trial can explicitly
reuse this slope with `reuse_derivative=True`. A trial from the
same unchanged starting state can likewise reuse k₁. Count seven
calls, or six when cached. A well-formed trial takes O(n) work
plus callbacks and O(1) scratch beyond the solver.

### Order and checks

For each rooted tree through order five form a differential
equation starting at zero. A leaf has derivative one and an internal
node has derivative equal to the product of its children. The exact
solution is t raised to the tree size divided by the product of all
subtree sizes, by integrating the children's monomials. Each such
system isolates one elementary differential of a smooth field in
the Taylor expansion. For the tableau above the stage factors are
one on leaves and the product over children of their previous-stage
factors dotted with the current row on internal nodes. Dot the
root factors with the output weights. By increasing tree size,
the reciprocals of the resulting coefficients are

    1 | 2 | 6,3 | 24,12,8,4 | 120,60,40,20,30,15,20,10,5.

The lower formula matches through the first four groups. Test
these identities with 2×10⁻¹⁴ absolute allowance for the rounded
coefficients and stage sums. The one-step errors have orders six
and five on sufficiently smooth systems with bounded derivatives,
giving fifth and fourth global order under the usual Lipschitz
condition on a bounded time interval. The tests also halve the
step on exponential decay, integrate a coupled oscillator in both
directions, inspect sample times, count calls and inject three
failures at each stage. For the timing data the stability polynomial
matches exp(z) through degree five and has degree-six coefficient
1/600. With |z|≤0.11, 0.0004|z|⁶ covers the difference from 1/720
and the higher Taylor terms. Add 2×10⁻¹⁵ for evaluation roundoff.

### Checks and timings

The largest scaled difference across 91,164 fields per host was
6.61×10⁻¹⁶ rounded up. Both CPU traces agreed bit for bit within
each implementation. Odeint had the lower median at all six sizes
on each machine. Kiln checks clocks, each stage and callback output
and retains both states. The measured difference includes those costs.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| n=1 | 95.6 (0.25) | 24.4 (0.013) | 92.5 (0.89) | 25.5 (0.091) |
| n=32 | 552 (0.58) | 209 (0.36) | 491 (0.72) | 185 (0.52) |
| n=4096 | 6.79e+04 (95) | 3.15e+04 (34) | 6.17e+04 (98) | 2.55e+04 (75) |

Keeping a solver beat rebuilding at all sizes on both hosts. Reusing
the first slope also reduced all twelve medians. At n=4096, rebuilding
cost 72,500 (340) on Intel and 64,800 (200) on AMD. Construction alone
cost 4,501 (35) and 2,861 (6). With the slope cached a trial took
63,200 (31) and 57,200 (53), respectively.

## C54 · Controlled steps

`solver.controlled_step(system, step)` attempts one advance, with
at most `max_retries` additional trials (default eight). It discards
any pending trial. Require a retry count from zero up to but excluding
⌊Int.max/7⌋ so counters fit. Both tolerances default to 10⁻⁸. Require
nonnegative finite values with at least one positive and relative
tolerance at most one. Require an unchanged law throughout retries.
Cross-call derivative reuse is opt-in as for C53.

Let E be the infinity norm of the componentwise absolute embedded
error divided by

    atol + rtol |yᵢ| + rtol |h| |k₁ᵢ|.

Pair the smallest and largest factors in the last product before
the remaining factor. Skip exactly zero error terms even at zero
scale. A positive error with a zero scale has infinite ratio.
Reject a nonfinite computed scale on a nonzero error. Tiny products
can round away. These are local estimates and cannot certify the
global solution or detect all stability problems.

If E≤1, commit exactly once and return `StepStatus.accepted`.
Propose h for E≥1/2 or h times 0.9 max(E,5⁻⁵)⁻¹ᐟ⁵ otherwise.
If that proposal overflows retain h. For E>1 reject, reducing h
by the factor max(0.2,0.9 E⁻¹ᐟ³). These controller exponents match
[Odeint](references.md#c54--controlled-advances). If a reduced
endpoint rounds to either boundary, try the adjacent representable
time toward the other one with stdlib `nextafter`. Require strict
progress to a shorter interval. A stalled initial clock raises
`no_progress`. A stalled reduction returns `resolution_limit`
with zero proposal. An exhausted budget returns `exhausted` with
a smaller proposal. On acceptance a proposal is advisory. Check the
next clock and cap the step to land on an intended final time.

`ControlledStep` reports the status, effective last step, next
proposal, last error ratio, attempts and callback count. Every
attempt begins at the same accepted point because trial data stay
in scratch until acceptance. Errors and unsuccessful returns leave
accepted state and time bits unchanged, including signed zeros.
A rejected candidate cannot be accepted later. A valid initial
derivative can remain cached. Callback effects persist. With m
attempts use 6m calls plus one on a cache miss, O(mn) arithmetic
and no extra arrays.

Tests force every retry budget from zero through four, a failure
mid-retry, overflowing error scale, the exact acceptance threshold,
a minimum clock spacing and relative-only zero dynamics. In both
directions log each accepted oscillator time up to |t|=4, compare
against sine and cosine within 6×10⁻¹⁰ for requested 10⁻¹¹ absolute
and relative tolerances and require a rejected trial. This empirical
trajectory limit covers propagation of many local errors.

All 39,938 rows per host agreed on status, attempts and callback
count. The maximum scaled differences were below 1.13×10⁻¹¹
for time, 1.61×10⁻¹¹ for state and 1.82×10⁻⁹ for the next step.
The last approaches the stated 2×10⁻⁹ limit. Different decisions
near E=1 remain possible. For these timings with fresh objects,
Kiln had a lower median on two of 18 Intel groups (acceptance and
rejection at 4096) and none of the AMD groups. No retry group
favored Kiln.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Accept, 1 | 595 (0.48) | 230 (0.22) | 270 (0.17) | 141 (0.039) |
| Reject, 1 | 620 (3.3) | 259 (0.89) | 274 (0.36) | 141 (0.13) |
| Retry, 1 | 1.15e+03 (1.6) | 510 (0.62) | 513 (0.2) | 261 (0.64) |
| Accept, 4096 | 1.93e+05 (3.9e+02) | 2.53e+05 (8.6e+02) | 8.12e+04 (95) | 6.06e+04 (1.2e+02) |
| Reject, 4096 | 1.93e+05 (6.2e+02) | 2.52e+05 (1.1e+03) | 8.13e+04 (1.3e+02) | 6e+04 (1.8e+02) |
| Retry, 4096 | 5.4e+05 (2.1e+03) | 3.99e+05 (2.5e+03) | 2.28e+05 (54) | 1.08e+05 (61) |

## C55 · Dense output

Construct `DenseStep(solver)` immediately after an accepted manual
or controlled step. At that point the swapped buffers contain both
endpoints, their slopes and the unchanged internal stages. The next
trial or controlled call invalidates this opportunity, including
an unsuccessful call. Before any acceptance or after invalidation,
construction raises `no_interval`. A successful snapshot is owned
and remains usable independently of the solver. It stores six
n-element lists (48n payload bytes). Construction and independent
copy take O(n) work and space. A move costs O(1).

The start and end times and dimension are available in O(1) from
`start_time()`, `end_time()` and `len`. The start can be greater than
the end. `component(t,i)` takes O(1) for a valid index. `value(t)`
returns a new vector in O(n) time and space. Require a finite t
in the closed interval. Return the original bits at either endpoint.
No operation calls the system. Reject nonfinite coefficients on
construction and nonfinite interpolated values on evaluation.

### Continuous extension

With u=(t−t₀)/h and v=(t₁−t)/h form the cubic Hermite blend of
the two states and their derivatives. Add h u²v²(a+ub), computing
a and b once from weighted differences kⱼ−k₁. The weights on k₁
are implicit since each column sums to zero including k₁.
For each row below, add the row multiplier times its intercept
or slope divided by its denominator to the corresponding weight.

| Stage | Multiplier | Intercept | Slope | Denominator |
|---:|---:|---:|---:|---:|
| 3 | 100 | 882725551 | −15701508 | 32700410799 |
| 4 | −25 | 443332067 | −31403016 | 1880347072 |
| 5 | 32805 | 23143187 | −3489224 | 199316789632 |
| 6 | −55 | 29972135 | −7076736 | 822651844 |
| 7 | 10 | 7414447 | −829305 | 29380423 |

The correction and its first derivative vanish at both ends.
Substitute the C53 tree factors into these continuous weights.
Through order four the result for tree size p is uᵖ divided by
the tree's subtree-size product. The output is a polynomial of
degree at most five, so checking six distinct u values would
suffice for exact polynomial identities in exact arithmetic.
The native floating tests check 129 values within 2×10⁻¹⁴ for
these eight monomials. They also halve h in each direction for
the oscillator, requiring a reduction above 20× in the largest
interior error, consistent with O(h⁵) local interpolation error.

Form the smaller blend weight from the nearer endpoint. Combine
the two tangent terms before adding the blend. In a straight-line
test spanning the largest finite positive duration, separately
adding the opposing tangents moved the midpoint by one ulp.
Factoring equal slopes restored the exact midpoint. Tests also
exercise the smallest positive query time, overflowing coefficients,
signed-zero endpoints, snapshots after retries and callback counts.
Use [separate timings](references.md#c55--continuous-extension)
for construction, evaluation from saved coefficients, rebuilding
per query and single-component access.

Both hosts agreed on the numerical traces. The maximum scaled
difference from Odeint was below 6.55×10⁻¹⁶ over 170,943 values
per host. C53 replay reproduced all 45,582 prior pairs. Odeint
had lower vector query medians at all sizes. Reuse reduced every
native median compared with constructing a new interval per query.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| n=1 | 65.6 (0.37) | 28.6 (0.0071) | 28.8 (0.79) | 15.9 (0.063) |
| n=32 | 291 (0.98) | 48.4 (0.058) | 162 (0.25) | 19.9 (0.015) |
| n=4096 | 3.07e+04 (41) | 4.82e+03 (8.9) | 1.76e+04 (35) | 1.49e+03 (1.6) |

At n=4096 the snapshot alone took 26,921 (169) on Intel and
10,476 (30) on AMD. Rebuilding for each vector took 57,300 (250)
and 28,100 (34). Reading a single component from an existing
snapshot took 23 (1.1) and 8.75 (0).

## C56 · Velocity Verlet

`VelocityVerlet(t,q,v,h)` copies equal nonempty finite vectors
and a finite time, requiring a finite nonzero signed step h.
The acceleration law depends on time and position alone. Use
`position()` and `velocity()` for borrowed views, `time()`,
`step_size()` and `len` for current time, nominal signed step
and dimension, all in O(1). The solver owns six vectors, 48n
payload bytes. Construction and deep copy take O(n).

`advance(acceleration)` uses the signed h, negated for
`backward=True`. The current tick changes by +1 or −1 respectively.
Use the epoch plus tick times the original h in one fused operation,
returning the original epoch at tick zero. Restrict ticks to
[−2⁵³,2⁵³] so conversion is exact. Reject a stalled or nonfinite
clock. The dynamical step size stays fixed even when rounding the
clock changes its apparent increment.

1. Kick by half a step to w=v+(h/2)a(t,q).
2. Drift to q′=q+hw. Compute a′=a(t′,q′).
3. Kick to v′=w+(h/2)a′. Commit all buffers and the time together.

Halve the larger magnitude in the kick product to avoid losing
a tiny h when acceleration is large. Reject nonfinite evaluations
and states. The committed time, position and velocity stay unchanged
on error. Invalidate the cached acceleration on failure. Enable
`reuse_acceleration=True` only with an unchanged law. Each successful
step returns its call count, two on a miss and one on a hit. Beyond
the resident buffers each advance uses O(1) scratch and O(n) work
plus calls.

In exact arithmetic the reverse half kick recovers w, the reverse
drift recovers q and the last reverse kick recovers v. For smooth
laws the position update is its Taylor expansion through degree
two. The trapezoidal acceleration update is accurate through the
same order because the position error is O(h³). Under bounded
derivatives and Lipschitz stability on a fixed time interval this
gives O(h²) global error. For a unit harmonic oscillator substitution
shows (1−h²/4)q²+v² is invariant. It controls the true energy only
for |h|<2. The method does not guarantee bounded energy in general.

Tests follow 8,192 steps of size 1/64 and reverse them. Check the
modified invariant and final state within 3×10⁻¹³ for these unit-scale
data, allowing accumulated floating error. Compare ordinary energy
drift with its O(h²) envelope, compare with uncached steps bitwise
and require 16,385 acceleration evaluations. Also halve h, check
the error ratio against four, sample a time-dependent acceleration
on a non-dyadic clock and verify rollback at either evaluation,
the drift and the final kick. [Time](references.md#c56--velocity-verlet)
prepared advances with and without acceleration reuse, plus setup.

Both hosts matched within 1.50×10⁻¹⁴ scaled difference over
1,088,504 fields each. The two native traces agreed bit for bit
and so did the external traces. Odeint had the lower median
in all twelve groups per CPU. Native acceleration reuse reduced
every measured median compared with recomputing both endpoint
accelerations.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Forward, 1 | 55.2 (0.011) | 15.7 (0.0046) | 22.1 (0.034) | 8.04 (0.0049) |
| Reverse, 32 | 157 (2.3) | 55.2 (0.013) | 73.8 (0.11) | 19.5 (0.0044) |
| Forward, 4096 | 1.82e+04 (1.2e+02) | 5.9e+03 (54) | 7.81e+03 (51) | 2.09e+03 (3.1) |
| Reverse, 4096 | 1.86e+04 (2.3e+02) | 5.82e+03 (27) | 7.8e+03 (34) | 2.1e+03 (0.62) |

For 4096 components, forward without reuse took 23,600 (360)
per step on Intel and 10,800 (38) on AMD. Constructing the
native solver for that fixture took 8,988 (63) and 3,343 (28).
