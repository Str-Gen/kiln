# E361–E364 · Exact binomial inference

[API and coverage](../binomial-inference.md) · [Boost.Math checks](../references.md#boostmath-binomial-inference) · [Mojo driver](../../benchmarks/binomial_inference.mojo)

## Evidence

At `616c4a3` AMD passed the complete locked wave
with formatting, build, 3,674 reported cases,
three standalone runners, 830 examples and eight
package clients. Intel passed the focused source
checks and the final package build with all 14
new cases and four examples. These eight clients
also passed generic x86-64 and AddressSanitizer
runs on AMD and compiled to AArch64 Linux objects.
Arm execution is unverified. A negative probe
confirmed that width three fails to compile.

The Boost.Math panels covered 35,584 confidence
limits and 624,960 p-values across alternatives,
widths and two input sets. Errors met the declared
5e−12 relative plus 2e−323 absolute allowance.
The largest relative difference was 3.02e−13.
The native suite separately enumerates coverage
for 4,160 combinations of trials, confidence
and true probability. It also checks an exact
subnormal case that rounded to zero before
moving the two-sided factor into the exponent.
Coverage is a property of the statistical
procedure. The numerical checks sample binary64
rounding behavior.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs and seven
batches per process following two warmups.
Use the [reference procedure](../references.md#boostmath-binomial-inference)
with `binomial_distribution<double>` for timing.
All shared checksums agreed over 2,352 measurements.
Report median ± MAD in ns for one limit, interval
or complete batch.

Cycle 64 observations of 1,000 trials with 132…195
successes, using .025 for individual tail areas
and .95 confidence for the interval. Keep the
outputs and add the nearest integer to 10^8
times the limit or endpoint sum.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Lower | 666 ± 1 | 603 ± 0 | 696 ± 15 | 592 ± 1 |
| Upper | 803 ± 0 | 689 ± 1 | 850 ± 20 | 679 ± 2 |
| Interval | 1466 ± 1 | 1292 ± 3 | 1391 ± 8 | 1270 ± 6 |

For m = 17 and 4,099, borrow m probabilities
following one padding element. Generate the
top 13 bits q from successive E357 states,
resetting the seed for each input. Use
¼+(q−4096)/131072. The small law has 17
successes in 64 trials. Central and directional
tests use 1,024 successes in 4,096 trials.
The boundary law has zero successes in 4,096
trials with p = q/8388608. Compare against a
loop constructing each Boost null law, calculating
the requested inclusive tails and writing a
reserved vector. Take max(1,1024 div m) calls
per batch. Include the owned output, keep every
list and round the sum of first, middle and
last results times 10^6 to an integer.

| Test | AMD w1 | AMD w8 | AMD Boost | Intel w1 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Central 17 | 3378 ± 8 | 826 ± 0 | 15628 ± 29 | 2863 ± 19 | 1737 ± 120 | 14963 ± 18 |
| Central 4099 | 900520 ± 331 | 163387 ± 400 | 4277810 ± 591 | 768859 ± 1092 | 325093 ± 294 | 4133858 ± 3075 |
| Small law 4099 | 528157 ± 1142 | 75314 ± 60 | 1586465 ± 810 | 424882 ± 1147 | 144057 ± 458 | 1519783 ± 3152 |
| Less 4099 | 800498 ± 700 | 155475 ± 251 | 2170147 ± 642 | 742726 ± 414 | 305387 ± 468 | 2105667 ± 3654 |
| Greater 4099 | 802612 ± 320 | 155665 ± 260 | 2173211 ± 451 | 741185 ± 1314 | 305472 ± 822 | 2106174 ± 3300 |
| Boundary 4099 | 94252 ± 550 | 9675 ± 11 | 71488 ± 30 | 50337 ± 31 | 20727 ± 62 | 40420 ± 163 |

At `5559218`, computing both beta integrals
for 4,099 central tests at w8 took 315 µs on
AMD and 606 µs on Intel. The observed-mass
identity reduced those times to 163 and 325 µs.
At the boundary replacing the beta integral with
a power cut the w8 times from 79 and 158 µs to
9.7 and 20.7 µs. Both changes use the same
inclusive-tail definitions.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.45 | 423668 | 147179 | 12032 |
| AMD Boost | 1.58 | 314684 | 155660 | 11776 |
| Intel Kiln | 4.04 | 457032 | 181448 | 19472 |
| Intel Boost | 2.95 | 375592 | 153650 | 13564 |

On both CPUs, aligned allocation breakpoints
showed no calls for scalar limits, a central
test or invalid final null. A valid 4,099-value
batch at w8 requested one 32,792-byte result.
Intel heaptrack saw 2,854 allocation calls across
the entire Boost driver including setup and
reporting.
