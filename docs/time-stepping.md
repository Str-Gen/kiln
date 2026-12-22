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
