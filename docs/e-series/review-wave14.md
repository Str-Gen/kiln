# E053–E056 · Paths and sampled data

[Parametric paths](../parametric-curves.md) own controls of a fixed
dimension. A `CurvePoints` table adapts generated coordinates. Both
paths share argument checks, SIMD batches and finite interpolation.
Catmull–Rom reuses the bracket lookup of the quintic and septic
Hermite splines. [Cardinal interpolation](../cardinal-interpolation.md)
shares uniform axis checks, compensated sums and power-of-two scaling.
The finite sinc path accepts existing series policies. Periodic data
uses a native real-input FFT. All shipped operations are pure Mojo.

## Correctness

The [Boost.Math panels](../references.md#parametric-and-cardinal-panels)
cover 230,904 rows on Intel. The entries below give the largest absolute
difference divided by max(1, absolute reference) in each shared field.
The direct comparison of Catmull–Rom tangents in the table covers
knots. The next section records the interior mismatch and its resolution.

| Component | Rows | Value | First derivative | Second derivative |
|---|---:|---:|---:|---:|
| Bézier | 82,560 | 7.51×10⁻¹⁶ | 1.30×10⁻¹⁴ | — |
| Catmull–Rom | 70,600 | 3.73×10⁻¹⁴ | 7.21×10⁻¹⁵ | — |
| Trigonometric | 38,872 | 6.22×10⁻¹³ | 4.19×10⁻¹² | 1.87×10⁻¹¹ |
| Whittaker–Shannon | 38,872 | 2.00×10⁻¹⁵ | 9.55×10⁻¹⁵ | — |

The Catmull–Rom parameter error was below 4.34×10⁻¹⁶. Periods agree
exactly. Trigonometric integrals and squared L² norms differ by at most
7.51×10⁻¹⁵ and 2.00×10⁻¹⁵. The native FFT also passed an independent
direct Fourier sum check for every length 1 through 269 at the four
construction widths. Replaying the previous quintic and septic panels
after factoring out interval search preserved every output byte.

| Panel | Native CSV SHA-256 | Boost CSV SHA-256 |
|---|---|---|
| E053 | `a59c366f1dd2a7e8304bd9b1e6c5d5ccc36774784c95a95a100320e7d6ba5beb` | `44d117d21812bc221728f17cf4ef7ff905a17af8f814d058b2f615ea66741ea5` |
| E054 | `66c1b2637973180082165ad27c2a9afb43f0498eed9cd606268cfcdc0d1f444b` | `dc7f733a7d3be1e939f8484c122d1d0a52faf7e816786df44bc414563000e600` |
| E055 | `be1159aeb3819a20edcbb3c3a25085fe8ec522d1969053a632215548a8b2af51` | `1beb1c58567818f97a5e3e20bab0e8fb8293049616fceb261f7574bbe6b1f5dc` |
| E056 | `3addc85ce79104d366bffcac6982ed91017d92250ff859651c11ebb9aebf0989` | `8f9221b48b22853aec9d3ae3b70ea817047346d544e0517e3c0630ea4a675ed3` |

## Catmull–Rom tangents

All 9,140 knot coordinates agreed with Boost's `prime` on the safe
knot calls. Of the 61,460 interior derivative coordinates, **61,432
exceeded the 10⁻¹¹ tolerance**. The largest discrepancy was 0.620780
rounded up. The pinned [value formula](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/catmull_rom.hpp#L185-L193)
uses the two-interval weights for the first quadratic blend. In the
[derivative formula](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/catmull_rom.hpp#L242-L264),
that blend uses weights left over from the central linear interpolation.

Consider controls (0,0), (1,0), (1,1), (0,1). On the first interval the
coordinates are t/2 + 3t²/2 − t³ and (t²−t)/2. At t = 1/2 both position
evaluators give (0.5,−0.125). Differentiating gives (1.25,0), the
Kiln result. The pinned reference gives (1.375,0.125). A
[regression test](../../tests/test_catmull_rom.mojo) evaluates the exact
polynomial and derivative throughout this segment, open and closed.

Independently recover every segment's cubic from Boost's **positions**
at local eighths 0, 2, 6 and 8. For each coordinate and node i,
form the Lagrange basis ∏(r−j)/(i−j) over the other three nodes j.
Differentiate the product with rational arithmetic at r = 0 through
8 and multiply by 8 divided by the physical interval length. Subtract
the segment's first position from each ordinate before the weighted
sum. Use the right interval at shared knots and the left interval at the
final endpoint. The largest normalized discrepancy from Kiln over all
70,600 coordinates was 1.11×10⁻¹³, below the original tolerance.
Keep both raw traces. Interior `prime` results are unsuitable as
reference values for a derivative timing comparison.

## Performance protocol

Run on an Intel Core Ultra 7 255H P core, logical CPU 3, AVX2, powersave.
Pin one driver at a time with `taskset -c 3`. Use Mojo 1.3.0 (421b1046),
host defaults and `-O3 --fp-mode contract=off -I build`. Use G++ 16.2.1
with `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` and
the linked Boost revisions. Run one preliminary native warm process.
Rotate executable order over three processes per implementation.
Discard two samples per case per process and retain seven. Use the
median and median absolute deviation across 21 samples and compare
within-process medians separately. Frequency variation limits
conclusions across executables.

Retain raw CSVs under `profiling/E053/intel/` through `profiling/E056/intel/`.
Each setup sample takes max(2, floor(4096/n)) fresh constructions from an
immutable input, including copying and disposal. Hold each result at a
compiler barrier. Consume n for Bézier, n plus the maximum parameter
for Catmull–Rom, n plus the period for periodic data and n plus the first
input for sinc. Construction uses target defaults except periodic
widths 1, 2, 4 and 8. Earlier builds used quadratic de Casteljau
reduction throughout, a general exponent path for derivative scaling,
and two divisions per noncentral derivative term of sinc.

For prepared queries use 257 arguments indexed by j = 73i mod 257 for
i = 0 through 256. Measure individual calls and allocated batches
separately. Width zero denotes individual calls. Compare widths 1, 2, 4,
8 with Boost calls and a Boost loop filling an owned vector. Include
allocation and disposal of a batch. For each component x add |x|+x/8
to the checksum. Validate work counts, positive finite durations and
checksums against independent Bernstein sums, interpolation pyramids,
direct Fourier sums and sinc series with a 2×10⁻¹⁰ normalized budget.

- [Bézier](../../benchmarks/bezier_curve.mojo) uses the 3D panel with
  seed 7 and n = 4, 9, 33. Take t = j/256. Repeat the query set
  max(2, floor(32768/(257n²))) times.
- [Catmull–Rom](../../benchmarks/catmull_rom.mojo) uses the same seed
  and open 3D paths of 7, 67, 4,099 controls. Evaluate positions at
  j/256 of the entire parameter interval. Evaluate tangents at supplied
  knots of index floor(j(n−1)/256). Repeat 31 times.
- [Periodic](../../benchmarks/cardinal_trigonometric.mojo) and
  [sinc](../../benchmarks/whittaker_shannon.mojo) use 7, 64, 257 and
  1,024 samples in mode zero of the [generators](../../benchmarks/curve_inputs.mojo).
  Take origin −3.5, spacing 0.25 and normalized coordinate
  n(j−96)/128 + 1/8. Measure value and first derivative for each,
  plus the periodic second derivative. Repeat max(2, floor(65536/(257n)))
  times.

## Selected medians in ns

### Construction per object

| Type | n | Native | Boost |
|---|---:|---:|---:|
| Bézier | 4 | 52.7 ± 3.29 | 8.93 ± 0.368 |
| Bézier | 33 | 235 ± 0.944 | 12.7 ± 0.242 |
| Catmull–Rom | 7 | 247 ± 1.63 | 89.8 ± 0.251 |
| Catmull–Rom | 4,099 | 78,850 ± 560 | 52,888 ± 1,661 |
| Periodic, FFT width 4 | 7 | 424 ± 3.83 | 259 ± 7.49 |
| Periodic, FFT width 4 | 64 | 921 ± 5.39 | 729 ± 18 |
| Periodic, FFT width 4 | 257 | 18,197 ± 92.5 | 14,288 ± 592 |
| Periodic, FFT width 4 | 1,024 | 15,650 ± 196 | 9,948 ± 90 |
| Sinc | 7 | 46.2 ± 3.65 | 9.84 ± 0.224 |
| Sinc | 1,024 | 4,416 ± 13.2 | 190 ± 10.2 |

### Per query

| Workload | n | Individual | Width 1 | Width 4 | Width 8 | Earlier 4 | Boost individual | Boost batch |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Bézier | 4 | 16.6 ± 0.706 | 18 ± 0.609 | 8.04 ± 0.0784 | 10.4 ± 0.145 | 7.94 ± 0.0261 | 16.3 ± 0.0656 | 15.1 ± 0.0812 |
| Tangent | 4 | 10.9 ± 0.257 | 12.3 ± 0.255 | 7.59 ± 0.0567 | 7.9 ± 0.105 | 7.58 ± 0.0289 | 16.6 ± 0.055 | 15.2 ± 0.0434 |
| Bézier | 33 | 146 ± 1.15 | 148 ± 1.88 | 55.8 ± 0.525 | 46.7 ± 1.77 | 365 ± 1.5 | 230 ± 0.395 | 232 ± 1.12 |
| Tangent | 33 | 144 ± 0.897 | 145 ± 0.73 | 54.7 ± 0.465 | 43.7 ± 0.807 | 348 ± 2.06 | 230 ± 0.185 | 229 ± 0.842 |
| Catmull–Rom | 7 | 21.7 ± 0.0181 | 23 ± 0.0246 | 14.6 ± 0.033 | 12.1 ± 0.122 | — | 6.43 ± 0.0143 | 6.39 ± 0.0069 |
| Knot tangent | 7 | 14.2 ± 0.0477 | 13.8 ± 0.0434 | 11.8 ± 0.119 | 10.3 ± 0.0875 | — | 9.3 ± 0.0105 | 9.13 ± 0.0126 |
| Catmull–Rom | 4,099 | 25.3 ± 0.107 | 26.5 ± 0.196 | 36.7 ± 0.167 | 24 ± 0.0953 | — | 8.86 ± 0.0685 | 9.44 ± 0.0808 |
| Knot tangent | 4,099 | 16.7 ± 0.0426 | 16.4 ± 0.064 | 36.7 ± 0.0939 | 22.9 ± 0.0934 | — | 12.4 ± 0.11 | 11.9 ± 0.0492 |
| Periodic | 7 | 17 ± 0.0139 | 16.5 ± 0.0198 | 24.3 ± 0.0575 | 33.2 ± 0.0473 | 23.8 ± 0.0444 | 10.1 ± 0.102 | 10 ± 0.115 |
| Periodic d1 | 7 | 17.7 ± 0.0201 | 17.2 ± 0.021 | 21.2 ± 0.0125 | 24.8 ± 0.0728 | 30.9 ± 0.0386 | 10.7 ± 0.104 | 10.7 ± 0.0653 |
| Periodic d2 | 7 | 18 ± 0.0196 | 17.5 ± 0.0217 | 21.2 ± 0.00908 | 24.8 ± 0.097 | 30.2 ± 0.0387 | 10.7 ± 0.105 | 10.8 ± 0.0388 |
| Periodic | 257 | 275 ± 0.251 | 273 ± 0.146 | 95.8 ± 0.278 | 70.7 ± 0.325 | 95.5 ± 0.14 | 232 ± 4.1 | 229 ± 0.518 |
| Periodic d1 | 257 | 278 ± 0.22 | 276 ± 0.245 | 93.8 ± 0.214 | 63.3 ± 0.208 | 105 ± 0.101 | 234 ± 0.389 | 234 ± 0.339 |
| Periodic d2 | 257 | 279 ± 0.317 | 277 ± 0.21 | 94.2 ± 0.3 | 63.4 ± 0.179 | 103 ± 0.432 | 232 ± 0.235 | 232 ± 0.282 |
| Periodic | 1,024 | 1,128 ± 8.11 | 1,117 ± 0.603 | 305 ± 0.613 | 176 ± 0.582 | 304 ± 0.251 | 959 ± 27.3 | 904 ± 1.16 |
| Periodic d1 | 1,024 | 1,118 ± 0.685 | 1,117 ± 1.18 | 306 ± 0.391 | 172 ± 0.243 | 319 ± 0.304 | 928 ± 0.809 | 928 ± 0.665 |
| Periodic d2 | 1,024 | 1,119 ± 0.798 | 1,118 ± 0.947 | 306 ± 0.385 | 172 ± 0.212 | 314 ± 0.296 | 920 ± 0.514 | 920 ± 0.527 |
| Sinc | 7 | 24.9 ± 0.233 | 23.6 ± 0.26 | 24.1 ± 0.104 | 31.1 ± 0.286 | 23.5 ± 0.0398 | 8.28 ± 0.0159 | 8.71 ± 0.0603 |
| Sinc d1 | 7 | 30.7 ± 0.046 | 31 ± 0.0831 | 22.8 ± 0.053 | 30.8 ± 1.74 | 33.5 ± 0.0468 | 15.8 ± 0.0561 | 16.1 ± 0.0587 |
| Sinc | 1,024 | 1,288 ± 4.97 | 1,284 ± 0.751 | 423 ± 0.28 | 408 ± 0.591 | 424 ± 0.644 | 770 ± 30.9 | 721 ± 7.29 |
| Sinc d1 | 1,024 | 1,570 ± 2.02 | 1,568 ± 0.92 | 575 ± 0.214 | 544 ± 0.728 | 632 ± 0.642 | 758 ± 23.3 | 895 ± 160 |

## Interpretation

All 8,757 timing records passed the checks above. The following ratios
compare batch medians within each native process on the Intel host.

- Four lanes took 1/2.17 to 1/2.27 of the scalar time per cubic
  Bézier position. At 33 controls, eight lanes reduced time by a factor
  of 3.09–3.26. The linear evaluation also removed the earlier quadratic
  cost outside the small-degree path.
- Catmull–Rom lookup depends on the control count and the arguments.
  Eight lanes reduced position time by a factor of 1.85–1.91 at seven
  points and only 1.10–1.14 at 4,099. At 4,099 the scalar batch won
  for knot tangents. Every width selects stored tangents at the knots.
  The lookup and indirect reads still cost time. Prefer width one for
  that workload and test a fast path for groups consisting only of knots.
- At seven samples the scalar batch was faster for both periodic and
  sinc values. At 1,024 samples eight lanes reduced time by a factor
  of 6.16–6.38 and 3.14–3.16 respectively. Periodic FFT setup was also
  sensitive to the construction width. At n = 257 the width-one
  build took 1.57–1.62 times as long as width four.

## Validation

Intel passed 30 focused and 43 related cases, including shape rules
and Hermite splines. Generic x86-64 ran the 30 new cases and 16 higher
Hermite cases. Twelve invalid specializations were rejected. The
new examples and both higher Hermite examples gave the same output
with source and package imports. Cross-compilation covered generic
AArch64, Cortex-A78 and Zen 5. Native AMD and Apple runs remain open.

Rechecked the source manifest after a clean Intel run. Formatting left
all 1,060 files unchanged and the package built successfully. All 320
test tasks passed. The 317 suite summaries cover 1,625 cases with no
failures or skips. Three additional tasks use assertions. All 318
example tasks passed. The linked-deque test retains its existing unused
loop variable warning. No new runner emitted warnings.
