# E137–E140 · Gamma-based sampling

[API](../gamma-sampling.md) · [Reference procedure](../references.md#gamma-sampler-panels) · [Driver](../../benchmarks/gamma_sampling.mojo)

## Generation and independent checks

Use the existing word engine and Box–Muller pair. At unit shape,
the negative logarithm of an open uniform midpoint gives a standard
exponential. For shape a above one, let d = a − 1/3 and propose
d times (1 + Z/(3√d))³ with a standard normal Z. Reject nonpositive
roots. Apply the Marsaglia–Tsang squeeze and logarithmic test.
Reuse the centered series for the difference between log(1+t)
and t when |t| ≤ 1/4. The [count panel](review-wave34.md)
passed again with this shared change.

For a below one multiply a draw of shape a+1 by U^(1/a).
Integrating the conditional density over the larger gamma gives
the smaller shape's density. Carry log(U) and a separately.
When dividing two draws, scale the two log corrections to the
smaller denominator before subtracting. This also handles two
corrections that separately overflow. Beta evaluates the smaller
to larger ratio, then normalizes. Fisher F normalizes by shape
before dividing on the ordinary path. The factor of two in each
chi-squared value cancels.

For integer degrees 1…8, each complete pair of squared normals
contributes −2 log(U), independent of angle. Combine up to four
open midpoint uniforms by multiplication before taking one log.
Each factor is at least 2⁻⁵³ so the product is at least 2⁻²¹².
Use one ordinary normal square for an odd remainder. Larger or
nonintegral degrees use gamma(df/2,2). All draws consume words
in scalar order, including rejection. The pinned standard library
provides elementary functions and normal and uniform generation.
The midpoints exclude zero and one and limit the simulated tails.

Native checks reconstruct coordinates with `std.math` trigonometry,
compare shape boosting with direct powers, normalize independent
gamma draws and replay batches against individual calls. Test
endpoint midpoints, two underflows, a scale that recovers a tiny
draw, invalid degrees, a rejecting stream and a ratio beyond
binary64. Equivalent transforms used at most 3 × 10⁻¹² relative
tolerance and 4 × 10⁻³²³ absolute slack.

## Statistical comparison

Both libraries generated 131,072 values for each of 44 parameter
sets. Compare to long double Boost.Math cuts at 0.001, 0.01,
0.1, 0.25, 0.5, 0.75, 0.9, 0.99 and 0.999. Evaluate the CDF
again at the actual binary64 cut. Test all nine cumulative counts
and ten bins, the mean for finite variance, and the centered
second moment for finite fourth moment. Apply the [predeclared
bounds](review-wave34.md#accuracy-and-replay). The largest fractions
of the budgets were 0.494 in Kiln and 0.441 in Boost. The native
suite checks selected CDF cuts and both moments over 32,768 draws.
Boost.Random uses a different gamma proposal and different word
consumption. This comparison checks the laws statistically.

## Measurements

Use the [count timing protocol](review-wave34.md#measurements),
with preallocated binary64 output and a sum consumed for each
buffer. All 1,260 checksums were stable within their respective
implementations. Times are median ± MAD in ns for 4,099 draws.

| Law | Kiln | Boost |
|---|---:|---:|
| Gamma 0.5, 2 | 271,238 ± 152 | 113,936 ± 175 |
| Gamma 1, 1 | 94,670 ± 126 | 17,509 ± 20 |
| Gamma 50, 1 | 153,642 ± 119 | 227,824 ± 1,109 |
| Beta 0.25, 0.5 | 461,826 ± 147 | 193,534 ± 120 |
| Beta 3, 10 | 300,482 ± 222 | 442,794 ± 1,552 |
| Chi-squared 1 | 103,410 ± 206 | 113,081 ± 292 |
| Chi-squared 8 | 87,572 ± 49 | 214,163 ± 382 |
| Chi-squared 49.5 | 153,580 ± 190 | 222,078 ± 1,097 |
| Fisher F 1, 24 | 434,082 ± 379 | 344,400 ± 1,179 |
| Fisher F 17, 35 | 295,390 ± 163 | 448,962 ± 1,298 |

The original eight-square loop took 438,196 ± 239 ns. Removing
the angles reduced that to 131,722 ± 19 ns. Combining the four
logarithms gave the final result above. This changes the stream.
All three versions passed the same moment and bin thresholds.
The executable text measured 46,300 bytes.

## Integration

Eight focused tasks and eight separate package clients each
took 4.7 seconds on four and five workers respectively.
Formatting left 1,387 files unchanged. The package measured
5,384,240 bytes. The lock stayed unchanged. Compilation rejected
invalid word sources and a wrongly typed output span.

All 806 tasks passed in 315.9 seconds with seven workers. The
404 test runners reported 1,983 passing cases and three successful
standalone runners. All 402 examples passed. Generic x86-64 passed
the 14 focused tests. The eight clients and benchmark compiled for
generic AArch64 without execution. Link checks covered 614 relative
links. Intel and Arm execution are pending.
