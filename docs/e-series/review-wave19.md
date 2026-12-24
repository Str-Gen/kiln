# E073–E076 · Probability kernels

The [API and derivation](../probability-kernels.md) describe the public
domain, direct complements and the common inverse algorithm. The
[Boost protocol](../references.md#incomplete-integrals-and-normal-tails)
specifies the revisions and the independent input streams. This review
records Intel results, including the default Boost discrepancies.

## Accuracy

For native widths 1, 2, 4 and 8 test the same coordinates. Compute
max(0, |v−r|−2·2⁻¹⁰⁷⁴)/max(|r|,2⁻¹⁰⁷⁴). The limit is 4×10⁻¹².
The table reports the maximum of this measure. Use the high precision
Boost replay in E073 group 4. In E074 group 5 check the two medians
separately as explained below. The sum of each pair passed its separate
absolute check. All 110,916 native rows were finite.

| Driver | Input rows | Native rows | Forward or unary | Inverse pair |
|---|---:|---:|---:|---:|
| [E073](../../benchmarks/incomplete_gamma.mojo) | 7,189 | 28,756 | 3.80×10⁻¹³ | 1.02×10⁻¹³ |
| [E074](../../benchmarks/incomplete_beta.mojo) | 7,189 | 28,756 | 1.68×10⁻¹³ | 1.55×10⁻¹⁴ |
| [E075](../../benchmarks/inverse_error.mojo) | 6,162 | 24,648 | 4.05×10⁻¹⁶ | — |
| [E076](../../benchmarks/owens_t.mojo) | 7,189 | 28,756 | 9.45×10⁻¹⁶ | — |

E073–E075 had zero measured difference across widths. The largest
width difference for Owen's T was 6.46×10⁻¹⁶. A group can promote
several integrals to a higher quadrature order. A native monotonicity
test at h = 12 initially found a small decrease going from a = 0.75
to a = 1. Using the scaled normal tail and the large-ha limit fixed
the regression. Tests also integrate the defining function after a
change to angle coordinates.

### Disagreements with the default reference

**Gamma transition.** All 2,228 out-of-budget fields over four widths
were in group 4. The default C++ run has 257 lower and 252 upper tail
differences per width, plus 24 on each inverse. For example, at
a = 1,073,741,824 and x = 1,074,582,528 the direct upper probabilities
are as follows.

| Implementation | Q |
|---|---:|
| Boost default binary64 | 2.1376544071986717×10⁻¹⁴⁵ |
| Boost with 113-bit significand, rounded on return | 2.1376548936225375×10⁻¹⁴⁵ |
| Kiln | 2.1376548936224084×10⁻¹⁴⁵ |

The default [gamma prefix evaluation](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gamma.hpp#L1042-L1129)
can raise a value close to one to a large power. A tiny change in
that base can have a large relative effect. Replay all 1,027 cases
of group 4 through the same four Boost functions at higher precision.
Keep `boost.csv` intact. Verify the replay independently using the
Poisson integer-shape identity at 52 decimal digits.

Start at mass exp(−x)xᵃ/a! with log(a!) from Stirling's expansion
through a⁻¹⁵. Here a ≥ 4096. For x ≥ a sum downward with ratio k/x
from k = a, excluding the starting mass, to obtain Q. Otherwise
include that mass and sum upward with successive ratios x/(k+1)
to obtain P. Sum relative to the starting mass and stop below 10⁻³²
or at exhaustion. The remaining terms decrease at least geometrically
with the last ratio. The 33,097,605 recurrence steps gave the same
rounded forward tails as the high precision replay. Default Boost
missed the budget on 509 of those input pairs. Kiln passed all of them.

**Beta median.** Group 5 has a ≤ 2⁻⁵¹, b ≥ 1 and p = 1/2.
At each input the two default Boost inverses returned the largest
positive subnormal, `0x0.fffffffffffffp-1022`. Kiln returned zero.
Weighting a Beta(a,1) density by the decreasing function
(1−t)^(b−1) puts at least as much probability to the left of any
cut. Thus I_x(a,b) ≥ xᵃ. Even at x = 2⁻¹⁰⁷⁵ we have xᵃ > 1/2,
so the median rounds to zero. Check all 8,216 such fields for both
the raw reference floor and Kiln's exact zero.

### Additional checks

For k = 1…2048 set v = k/512. Check gamma shape 1/2 and beta
shapes (1/2,1) at p = v·2⁻⁵³⁷ against πp²/4 and p² respectively.
The higher-order gamma terms are below the rounding margin on these
points. Check the beta upper inverse for (1,1/2), (1,2) and (1,1)
at p = v times 2⁻²⁷, 2⁻¹⁰⁸ and 2⁻⁵⁴ against 1−p², 1−√p and
1−p. Compute with 100 decimal digits and round once. The initial
log-only implementation missed 480 roundings. Retaining the
coordinates, using exact unit-shape powers and testing the midpoint
of the first subnormal reduced this to zero in 10,240 checks.

For a separate round-trip stress test, combine all pairs of the
following 38 shapes and 21 probabilities. Test both gamma directions
at each first shape and both beta directions for each shape pair.

```text
a,b = 5e-324 1e-319 1e-308 1e-296 1e-220 1e-135 1e-50 1e-19 1e-16
      1e-11 1e-6 0.0007 0.003 0.125 0.5 0.984375 1 1.015625 1.5
      2 7.99 8 16 128 511.9 512 1000 1e4 999900 1e6 1e9 1e16
      1e24 1e60 1e200 1e297 1e307 max_finite
p = 5e-324 1e-315 1e-298 1e-220 1e-50 1e-38 1e-19 1e-16 1e-11
    1e-6 0.0007 0.003 0.125 0.25 0.475 0.5 0.625 0.95 0.99
    0.99999 0.9999999999999999
```

Evaluate the direct tails at x ± (8×10⁻¹²x + 3·2⁻¹⁰⁷⁴), clipped
to support. Use the limiting probabilities above the finite range.
Require the target between the resulting probabilities with allowance
4×10⁻¹²p + 4·2⁻¹⁰⁷⁴. This consistency check exposed 181 failures
for a = 1 and large b. For instance the initial inverse for b = 10²⁴
and p = 1/2 returned zero. Using `expm1` based on the exponent of
the root retained 6.931471805599453×10⁻²⁵. All 62,244 checks passed
after the change. The finite panels do not establish correct rounding
throughout the domain.

## Intel timings

Use the Intel Core Ultra 7 255H with AVX2, powersave, pinned to
P core 3, Mojo 1.3.0 (421b1046), G++ 16.2.1 and the
[recorded flags](../references.md#inference-panels). Prepare contiguous
inputs before timing at n = 7, 67, 1,027 from the first n rows of each
deterministic group. The [timing helper](../../benchmarks/gamma_timing.mojo)
uses max(2,⌊1024/n⌋) calls per sample. Rotate the first width, discard
two warmup samples and retain seven. Use an extra native process to warm
up, then three separate rounds, starting with Boost in the second.
Report the median of the three per-process medians in ns per complete
batch including output allocation and disposal.

- E073 uses j = 0,1,2,3,6. E074 uses 0,1,2,4,6. Mode 0 returns
  both tails. Boost calls its two scalar functions separately.
  Modes 1 and 2 solve for a lower and upper quantile respectively.
  The two discrepancy groups above are excluded from timings.
- E075 uses every j with modes 0 and 1 for inverse erf and erfc.
  E076 uses every j with mode 0 for Owen's T.
- Keep the entire output live. At positions 0, ⌊n/2⌋ and n−1 sum
  lower + 3·upper for a pair or |y| + y/4 for a scalar. Consume
  that score every repetition. Require finite positive timings and
  scores within 4×10⁻¹²(1+|reference|) of the corresponding raw
  records times the repetition count. The C++ drivers use a fresh
  reserved vector per batch. For 1,027 inputs the native output
  holds 16,432 bytes of pairs or 8,216 bytes of scalars, excluding
  allocator metadata. Internal workspaces have bounded size per group.

All 15,435 recorded checks passed in
`profiling/E0NN/intel/final-{mojo,boost}-{1,2,3}.csv`. Selected
results for n = 1,027 follow.

| ID | j | Mode | Width 1 | Width 2 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|---:|---:|---:|
| E073 | 0 | 0 | 234479.0 | 175535.5 | 141075.5 | 121096.5 | 294866.5 |
| E073 | 0 | 1 | 1509217.5 | 1007972.0 | 650560.5 | 588021.0 | 525463.5 |
| E073 | 2 | 0 | 147570.5 | 130083.5 | 93104.0 | 79305.0 | 211258.5 |
| E073 | 2 | 1 | 789862.0 | 701851.5 | 518266.0 | 483426.0 | 429394.5 |
| E073 | 6 | 0 | 238748.0 | 243645.0 | 258206.0 | 232867.0 | 309458.5 |
| E073 | 6 | 1 | 1167681.0 | 1220561.5 | 1059156.0 | 1001356.5 | 432373.5 |
| E074 | 0 | 0 | 269204.5 | 219294.0 | 181496.5 | 160156.0 | 746895.0 |
| E074 | 0 | 1 | 1683699.0 | 1232623.0 | 762382.0 | 675333.5 | 1359081.5 |
| E074 | 2 | 0 | 121721.0 | 108539.0 | 87428.5 | 87437.0 | 206428.0 |
| E074 | 2 | 1 | 1224316.0 | 954049.5 | 622489.0 | 560948.0 | 910265.0 |
| E074 | 6 | 0 | 481080.5 | 582489.5 | 627412.5 | 520224.5 | 2409018.5 |
| E074 | 6 | 1 | 2197926.5 | 2527722.5 | 2493974.0 | 2153233.0 | 3144532.0 |
| E075 | 0 | 0 | 147955.5 | 66170.5 | 34772.5 | 23390.0 | 8361.0 |
| E075 | 0 | 1 | 148185.0 | 66664.0 | 35206.0 | 24650.0 | 8426.0 |
| E075 | 2 | 0 | 5398.0 | 4836.5 | 4426.0 | 5213.0 | 35450.5 |
| E075 | 2 | 1 | 199729.0 | 138325.5 | 77317.0 | 51253.0 | 18779.5 |
| E076 | 0 | 0 | 99226.0 | 56215.5 | 32126.0 | 28559.5 | 20178.0 |
| E076 | 2 | 0 | 70182.0 | 43398.0 | 30778.0 | 35738.5 | 89041.5 |
| E076 | 6 | 0 | 69361.5 | 62704.0 | 63999.5 | 60324.0 | 32602.0 |

For all 245 configurations at n = 1,027, divide the range of the
three process medians by their median. The median of these relative
ranges was 0.78%, with a maximum of 153%. The median absolute
deviation of the seven individual samples, divided by the process
median, had median 0.15% across those 735 processes and configurations.
Variation between runs was especially high on E075. Its median
relative range was 55.6%. A second complete run with the same
binaries, saved under `repeat-`, passed all 15,435 additional score
checks and gave 54.9% for E075. For example, the repeat's width 1
central inverse erf medians were 148,002, 147,924 and 330,320 ns.
Keep the original table and avoid ranking similar cross-process times.

Homogeneous inputs often benefit from wider groups. The mixed beta
panel exercises several distinct kernels in one group, so width 8
offers little benefit there. For inverse erf the central native path
still spends time in repeated forward calls. Boost's central path
is considerably faster on this input. The processes have variable
clock rates and different allocation strategies. Use the same-process
measurements below to evaluate the solver changes.

### Paired solver measurements

Use n = 67 and 1,027, j = 0,1,2,6, all three E073 and E074 modes
and widths 1,4,8. In one native executable alternate measurement
order by sample and position in the width rotation. Use negative
widths in the raw files for the previous algorithm. Repeat in
three processes, seven scored samples after two warmups each.
All 6,048 checks passed in `paired-final-{1,2,3}.csv`. Report the
range of prior/current median time ratios across the three processes.

For the prior algorithm recompute gamma and beta scales at each
evaluation. Reject transformed steps of magnitude ≥ 1/2. Stop only
when the residual vanishes, a step rounds to the same coordinate
or the bracket reaches adjacent values. Use the endpoint power seed
for either beta shape below 8 and the uncorrected normal logit for
larger shapes. The current algorithm caches shape terms, accepts
interior updates with transformed magnitude below 12 and retains the
last correction at the small-step threshold. It also uses mean and
skew corrections to the beta seed and an endpoint estimate in far tails.

| n = 1,027, width 8 | j | Both tails | Lower inverse | Upper inverse |
|---|---:|---:|---:|---:|
| Gamma | 0 | 0.887–0.947 | 2.019–2.071 | 1.989–2.012 |
| Gamma | 2 | 0.864–1.013 | 1.357–1.365 | 1.497–1.513 |
| Gamma | 6 | 0.923–0.992 | 1.832–1.843 | 1.830–1.838 |
| Beta | 0 | 1.250–1.300 | 3.110–3.156 | 3.129–3.173 |
| Beta | 2 | 0.979–1.002 | 2.990–2.996 | 2.939–2.940 |
| Beta | 6 | 0.963–0.972 | 1.786–1.794 | 1.775–1.783 |

Count iterations by instrumenting the active-set loop independently
of timings. At j = 2 for the lower beta inverse, width 8, the mean
over 129 groups dropped from 15.0 to 4.1 passes. An intermediate
variant took 45 passes at (a,b,p) = (3.71875,10.09375,0.607177734375).
After approaching the answer within a few ulps the eighth pass
forced a bisection into a distant part of the interval. The final
correction rule resolved that case. The new shared path still costs
extra work on some direct gamma groups, where the normalizer is
needed only once.

## Integration

The 17 focused suites reported 126 tests, including 24 new cases.
All 17 examples matched when run from source and against the compiled
package. Seven invalid widths failed to compile. Regression checks
reproduced 57,344 inference rows and the 35,150-row probability grid.
The four new modules and four related components passed generic
x86-64 execution on Intel. The AArch64, Cortex-A78 and Zen 5 results
cover compilation only. Execution on blue1 remains pending.

GNU `size` reports 340,313, 389,769, 123,837 and 75,589 text bytes
for the four native drivers in ID order. A program using all four
widths and both inverse directions pays for each specialization.
The shared shape and solver code adds no persistent mutable storage.

A separate Intel checkout used the locked offline environment. Formatting
left 1,159 files unchanged, and the package contained 4,678,858 bytes.
All 340 test tasks passed. The 337 suite summaries reported 1,745 cases,
zero failures and zero skips. The two B-tree tasks and ball-tree
invariant task completed independently. All 338 example tasks passed.
The input manifest had SHA-256
`c615e4047a641d21fb6654882a0c29b1cd4a2bc90320d0c8b32cf2384a77d0bb`
before and after verification. The existing unused assignment warning in
`tests/test_linked_deque.mojo` is outside this change.
