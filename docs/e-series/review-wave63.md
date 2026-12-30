# E249–E252 · Uniform splines and vector curves

[Contracts and proofs](../uniform-splines.md) · [Reference panels](../references.md#boostmath-uniform-splines-and-vector-curves) · [Driver](../../benchmarks/uniform_splines.mojo)

The library shares cardinal grid checks, endpoint scaling, a
factored Hermite basis, local rational weights, the relative
denominator guard and the `CurvePoints` provider. Quadratic and
quintic interpolation use independent derivative systems with
linear work. Tests include global and piecewise polynomials, extreme
exponents, partial SIMD groups and direct comparisons against scalar
interpolators. Compile probes reject unsupported degrees, derivative
orders, dimensions and widths.

Both Linux x86-64 hosts ran all four source test runners (24 cases)
and examples. Both packages passed all eight clients. The frozen
AMD suite passed 3,127 cases, three standalone runners and 718
examples.
All generic x86-64 and AddressSanitizer clients passed on AMD.
All eight compiled to AArch64 Linux objects. Arm execution remains
unverified. The separate Boost comparison records two different
low-degree derivative conventions and the error budgets for the
common domains.

## Reproduction

Use the [wave 59 hosts, compiler flags and affinity](review-wave59.md#reproduction),
with `benchmarks/uniform_splines.mojo` and the Boost.Math revision
linked above. Use three processes per driver on idle CPU 3, each
with two warmup and seven measured batches. Sizes n = 9, 33, 257
and 4,097 use fixed data without random seeds. Construct inputs
outside timing, including a one-element offset for the basis and
uniform spans. Include output allocation and disposal. Keep results,
quantize floating checksums to the nearest 1/1024, and consume n
for construction. All 5,544 measured batches agreed on checksums.

* Evaluate the degree-five cardinal basis and separately the second
  derivative on ((37i mod 129)−64)/16. Allocate an n-vector and
  consume its middle and last entries. Repeat max(1,⌊32768/n⌋).
* For quadratic and quintic curves use observations
  (((67i + 3i²) mod 89)−44)/16, step h = 1/4 and origin −1.5.
  Estimate all boundary data. Repeat construction max(1,⌊8192/n⌋)
  times. Separately evaluate 8,192 queries at sample coordinates
  (37i mod (n−1))+1/4 on the prepared curve. Consume the sum of
  value, h times the slope and, for quintics, h² times the second
  derivative. Check every sample before timing.
* For vector interpolation use times i and coordinates k = 0,1,2
  equal to (((i+19)(k+3)17 mod 83)−41)/8. Use degree three.
  Repeat construction max(1,⌊4096/n⌋) times, copying input tables
  before moving them to Boost within the timed region. Query
  (i mod (n−1))+1/4 for max(1,⌊16384/n⌋) iterations. Separately
  measure point and tangent, consuming the sum of all coordinates.
  Include scalar exponent tracking and three prepared independent
  scalar interpolators as native baselines where applicable.

## Timings

Median nanoseconds per operation at n = 257 with median absolute
deviations in parentheses. Basis timings cover the entire batch.
For vector queries widths pack coordinates of one point.

| Host and operation | Width 1 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|
| AMD basis | 2,312 (3.8) | 906 (0.5) | 537 (1.1) | 966 (1.2) |
| AMD second derivative | 1,521 (0.8) | 597 (1.3) | 350 (1.4) | 763 (0.9) |
| AMD point | 894 (1.0) | 497 (1.1) | 509 (0.5) | 230 (0.7) |
| AMD tangent | 2,215 (4.1) | 1,192 (1.7) | 1,195 (1.1) | 802 (0.6) |
| Intel basis | 2,226 (7.9) | 963 (5.7) | 719 (5.5) | 845 (1.1) |
| Intel second derivative | 1,516 (2.2) | 643 (1.2) | 515 (2.0) | 632 (4.4) |
| Intel point | 955 (2.3) | 531 (1.8) | 754 (2.3) | 211 (1.3) |
| Intel tangent | 2,330 (2.3) | 1,310 (1.8) | 1,784 (1.4) | 501 (1.0) |

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Construct quadratic | 2,754 (4.5) | 1,154 (0.6) | 2,674 (6.6) | 1,072 (0.7) |
| Query quadratic | 14.23 (0.02) | 10.28 (0.01) | 14.77 (0.01) | 11.47 (0.03) |
| Construct quintic | 3,673 (9.0) | 2,897 (3.6) | 4,189 (7.0) | 2,830 (6.5) |
| Query quintic | 29.91 (0.02) | 104.49 (0.05) | 29.57 (0.01) | 91.82 (0.08) |
| Construct vector curve | 10,285 (29.4) | 1,591 (4.7) | 7,441 (14.1) | 2,484 (30.8) |

Three scalar interpolators took 1,799 (1.7) and 1,607 (4.6) ns on
AMD and Intel. With separate exponents throughout, point queries
took 9,797 (9.7) and 5,403 (14.0) ns. The normalized table helps
on both hosts. At n = 9 the width-one and width-four point medians
were 38.5 and 21.5 ns on AMD, 45.5 and 23.9 ns on Intel. The same
ordering held at n = 4,097. Boost used less time for point queries
at all three sizes. Kiln checks cancellation, tracks rounding
residuals and supports exponent recovery. Width four suits these
three-coordinate points. General defaults stay at one.

The Mojo driver built in 2.80 s on AMD and 4.86 s on Intel, with
179,871 and 177,890 text bytes. These are single build observations.
Peak native timed RSS reached 13,312 and 21,652 KiB. Separately
trace `KGEN_CompilerRT_AlignedAlloc` on Intel with GDB, n = 17,
times and uniform samples i, points (i,1,0) and width four. The
basis batch requested one 136-byte buffer. Quadratic, quintic and
vector curve construction requested 3, 3 and 4 buffers totaling
400, 888 and 952 bytes respectively. Prepared queries at 0.25
and vector fallbacks at 10⁻³⁰⁰ made no list allocations.
