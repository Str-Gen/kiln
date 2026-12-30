# E381–E384 · Spherical projections

[Contract](../spherical-projections.md) · [Boost checks](../references.md#boostgeometry-spherical-projections) · [Driver](../../benchmarks/spherical_projections.mojo)

## Evidence

At `54de175` the locked AMD wave passed formatting,
build, 3,745 reported cases, three standalone runners,
850 examples and eight package clients. Intel ran the
focused source tests, examples and build, then 24
cases including sphere sampling and distance and four
examples against the final package. These ten clients
also passed generic x86-64 and AddressSanitizer runs
on AMD and compiled to AArch64 Linux objects. Arm
execution remains unverified.

Across all four maps the final panels compared
1,320,960 coordinates. The largest scaled forward
errors against long double Boost.Geometry were
4.17×10⁻¹⁵ for Mercator and 8.14×10⁻¹⁶ for
stereographic. Maximum absolute inverse errors were
4.27×10⁻¹⁴ and 4.98×10⁻¹³ degrees respectively, with
wrapped longitudes. These shared grids exclude the
singularities. Independent geometric tests include
pole conventions, both sides of the Mercator seam,
an unresolved antipode, extreme finite coordinates
and odd batches. A regression test caught a rounded
full-turn subtraction losing 4.96×10⁻¹⁶ radians.
The new residual check also preserves the side of
the cut when a difference rounds to exactly 180°.

## Method

Follow the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs, two warmup and
seven measured batches per process. For n = 17 and
4,099, use E381's point and E382's plane formulas
with k = 137j + 13, j = 1…n. Start both arrays one
record in. Prepare the central meridian at 31.25°
and the tangent center at (31.25°,−42.5°). Use
binary64 on both sides, including angle conversion
and a fresh result vector. Each batch executes
max(2,8192 div n) calls. Keep all results and probe
both components at index n div 3. Sum the integer
part of 32·abs(x)+0.375 and three times the same
expression for y. All shared checksums agreed over
1,680 measurements.

Median ± MAD in ns per complete array.

| Operation | AMD w1 | AMD w4 | AMD w8 | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Mercator 17 | 552 ± 2 | 188 ± 0 | 126 ± 0 | 181 ± 0 | 954 ± 290 | 204 ± 2 | 174 ± 13 | 435 ± 96 |
| Stereo 17 | 538 ± 1 | 151 ± 0 | 109 ± 0 | 270 ± 0 | 442 ± 110 | 141 ± 1 | 131 ± 1 | 370 ± 122 |
| Mercator 4099 | 125189 ± 116 | 34963 ± 10 | 19144 ± 10 | 43831 ± 40 | 108128 ± 125 | 41770 ± 25 | 31816 ± 705 | 42161 ± 4742 |
| Inverse Mercator 4099 | 71268 ± 76 | 23946 ± 65 | 20436 ± 50 | 39200 ± 26 | 57053 ± 624 | 25358 ± 77 | 25652 ± 63 | 34954 ± 3379 |
| Stereo 4099 | 128228 ± 30 | 23956 ± 10 | 13346 ± 15 | 64257 ± 95 | 81815 ± 340 | 26580 ± 26 | 25392 ± 74 | 51322 ± 4072 |
| Inverse stereo 4099 | 125244 ± 130 | 42364 ± 10 | 27592 ± 15 | 258110 ± 516 | 122248 ± 1665 | 55644 ± 34 | 50818 ± 40 | 211264 ± 1821 |

Relative to `e4319c0`, using the paired polynomial
on reduced angles cut the w8 stereographic median
at 4,099 points from 121.7 to 13.3 µs on AMD and
72.3 to 25.4 µs on Intel. The corresponding
Mercator medians fell from 54.9 to 19.1 µs and
51.1 to 31.8 µs. The seam fix adds scalar work.
Width-one Mercator rose from 114.8 to 125.2 µs and
98.1 to 108.1 µs. Retain the correction for its
tested effect at the dateline. The inverse formulas
use neither the forward reduction nor this seam fix.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.36 | 401512 | 108213 | 11776 |
| AMD Boost | 1.36 | 482928 | 29566 | 11520 |
| Intel Kiln | 4.00 | 415424 | 119133 | 19460 |
| Intel Boost | 1.84 | 696208 | 29288 | 13568 |

Each width-eight operation on 4,099 prepared points
made one aligned allocation of 65,584 bytes on each
CPU, exactly the output size. The Intel heaptrack
trace for the whole Boost driver contained 17,430
allocation calls including setup and output.
