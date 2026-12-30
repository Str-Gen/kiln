# E377–E380 · Exact affine units

[Contract](../affine-units.md) · [Boost checks](../references.md#boostunits-affine-points) · [Driver](../../benchmarks/affine_units.mojo)

## Evidence

At `92adca9` the locked AMD wave passed formatting,
build, 3,732 reported cases, three standalone runners,
846 examples and eight package clients. Intel ran the
focused source tests, examples and build, then 13 new
cases and four examples against the final package.
Generic x86-64 and AddressSanitizer runs passed on AMD.
All eight clients compiled to AArch64 Linux objects.
Arm execution remains unverified.

Across the four small-value panels all 573,475 fields
matched Boost.Units and Boost.Rational. Another 245,790
full-width results matched Boost.Multiprecision,
including 210,492 expected errors for unrepresentable
answers. All five panels matched again after folding
the conversion constants. Compile probes covered
invalid scales and origins, dimension mismatches,
implicit origin changes and addition of two points.
Native tests also probe reductions with shared factors,
signed minima, reversible differences and cancellation
after intermediate overflow.

## Method

Follow the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs, two warmup and
seven measured batches per process. Use E377's A and B
coordinates and reading pairs, restarting with seed
20261230 at n = 17 and 4,099. Prepare all input fractions
outside the timer. Register direct A to B conversion
in Boost with factor 27/10 and offset −46387/100.

Compare local order in A, A to B, A minus B, A plus a B
displacement and A minus A. For cancellation use n = 129
readings repeating 0,1,2. Convert through the map Mx−M
where M is the largest signed 64-bit integer, using
`cpp_rational` on the reference side. Take max(1,4096 div n)
calls per batch. Sum comparison bits or the low 16 bits
of numerator XOR denominator. All shared checksums
matched across 924 measurements.

Median ± MAD in ns per complete array.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Convert 17 | 205 ± 0 | 361 ± 0 | 607 ± 152 | 1163 ± 160 |
| Order 4099 | 3045 ± 1 | 10686 ± 29 | 4281 ± 516 | 39455 ± 2061 |
| Convert 4099 | 53821 ± 1342 | 88765 ± 992 | 179659 ± 26768 | 163536 ± 3457 |
| Difference 4099 | 199642 ± 3446 | 176807 ± 7391 | 274982 ± 16526 | 307838 ± 1290 |
| Translate 4099 | 155815 ± 5578 | 102755 ± 4207 | 224448 ± 2455 | 198214 ± 1182 |
| Local difference 4099 | 33851 ± 1061 | 43295 ± 1842 | 75382 ± 3764 | 79795 ± 1669 |
| Cancel 129 | 6109 ± 1 | 12827 ± 92 | 9680 ± 14 | 18949 ± 26 |

Relative to `ba359fd`, folding both constants and doing
two bounded reductions cut the 4,099-conversion median
from 308 to 54 µs on AMD and 386 to 180 µs on Intel.
The cancellation medians fell from 35.8 to 6.1 and
41.7 to 9.7 µs. Intel's conversion run had a MAD of
27 µs. The difference with Boost there is smaller
than this variability. AMD's mixed difference is
still slower than Boost.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.90 | 393500 | 66482 | 11776 |
| AMD Boost | 1.48 | 351020 | 78224 | 11776 |
| Intel Kiln | 3.05 | 409804 | 67447 | 17280 |
| Intel Boost | 3.58 | 417956 | 84394 | 13568 |

On both CPUs the aligned allocator saw no calls for
conversion, subtraction or translation with readings
−7/151 and 7/233, or for M·2−M. The fallback for
larger coefficients can allocate big integers.
Intel heaptrack recorded seven calls across the whole
Boost driver including its input arrays.
