# E385–E388 · Haar transforms

[Contract](../haar.md) · [Boost checks](../references.md#boostmath-haar-filters) · [Driver](../../benchmarks/haar.mojo)

## Evidence

At `f6ba77d` the locked AMD wave passed formatting,
build, 3,758 reported cases, three standalone runners,
854 examples and eight package clients. Intel ran the
focused source tests, examples and build, then 13 new
cases and four examples against the final package.
All eight clients passed generic x86-64 and
AddressSanitizer runs on AMD and compiled to AArch64
Linux objects. Arm execution remains unverified.

Five widths agreed exactly on the 931,300 tested
coefficients and reconstructed samples. The largest
absolute differences against compositions of long
double Boost.Math filters were 3.56×10⁻¹⁵ for one
stage in either direction, 4.27×10⁻¹⁴ for the
pyramid and 1.25×10⁻¹⁴ after thresholding. Replaying
the last three panels after changing the scratch
layout kept the same maxima. This comparison checks
the filter arithmetic and a separately assembled
transform. Boost supplies the two rows.

Native tests check independent sum trees, carries,
odd endpoints, energy, exact threshold ties,
overwide intermediate sums, error order, reconstruction
and borrowed bands. Compile probes rejected width 32,
mutation through a read-only band and a span escaping
its owner. A one-lane shuffle followed by finite
classification failed LLVM translation on the pin.
Width one uses the scalar pair loop.

## Method

Use the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs, two warmup and
seven measured batches per process. Use E385's formula
at n = 17, 4,099 and 65,539, starting the Mojo span
one element in. Time one analysis, one synthesis from
arbitrary bands, full decomposition from the original,
reconstruction from a prepared pyramid and each
threshold mode at 1.123. Allocate and return a new
result each time. Consume all results and sum
floor(32·abs(output[n div 3])+0.375). Use
max(2,32768 div n) calls per batch. All shared
checksums agreed over 3,780 measurements.

The binary64 reference applies the two Boost rows
as dot products. It writes one output for a single
stage. For full analysis it copies each subsequent
transformed prefix from half-size scratch. For
reconstruction it first copies the packed coefficients,
edits details when requested, then synthesizes into
a full second buffer, copying each intermediate prefix
back. The reference depth list is prepared outside
the timed region.

Median ± MAD in ns per complete array.

| Operation | AMD w1 | AMD w4 | AMD w8 | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Analysis 17 | 27.94 ± 0.02 | 19.22 ± 0.06 | 18.09 ± 0.21 | 8.46 ± 0.01 | 44.51 ± 8.62 | 18.23 ± 0.20 | 19.97 ± 1.72 | 8.72 ± 1.33 |
| Soft 17 | 89.92 ± 0.18 | 72.87 ± 0.37 | 78.67 ± 0.16 | 47.20 ± 0.12 | 71.25 ± 0.57 | 64.44 ± 1.44 | 69.24 ± 2.27 | 59.75 ± 0.11 |
| Pyramid 4099 | 8903 ± 9 | 2736 ± 6 | 2009 ± 16 | 1185 ± 4 | 9011 ± 61 | 3722 ± 12 | 3646 ± 27 | 2428 ± 108 |
| Analysis 65539 | 69430 ± 276 | 19700 ± 86 | 15378 ± 160 | 10606 ± 50 | 77848 ± 388 | 31808 ± 410 | 32198 ± 248 | 26518 ± 297 |
| Synthesis 65539 | 78874 ± 195 | 15994 ± 110 | 14577 ± 85 | 7847 ± 80 | 61594 ± 982 | 29712 ± 812 | 29948 ± 890 | 18922 ± 716 |
| Pyramid 65539 | 142284 ± 406 | 42985 ± 160 | 34598 ± 135 | 22074 ± 416 | 150377 ± 764 | 65989 ± 368 | 68154 ± 392 | 59416 ± 498 |
| Restore 65539 | 156832 ± 326 | 30977 ± 110 | 27386 ± 446 | 130822 ± 651 | 116261 ± 402 | 49973 ± 794 | 51102 ± 1110 | 315300 ± 1508 |
| Hard 65539 | 183682 ± 155 | 35874 ± 95 | 27948 ± 60 | 135044 ± 285 | 128160 ± 818 | 57189 ± 466 | 56030 ± 944 | 325574 ± 2958 |
| Soft 65539 | 183732 ± 246 | 38398 ± 55 | 28518 ± 85 | 135645 ± 340 | 142174 ± 800 | 62094 ± 1100 | 60466 ± 624 | 341986 ± 2906 |

Relative to `61e1da0`, alternating the two buffers
and filtering during synthesis cut w8 restoration
at 65,539 from 41.4 to 27.4 µs on AMD and 65.8 to
51.1 µs on Intel. Soft thresholding fell from 46.4
to 28.5 µs and 72.0 to 60.5 µs. Single-stage
synthesis shares the new split-span interface, with
filtering compiled out. Its AMD scalar median rose
from 72.2 to 78.9 µs while width four fell from
17.2 to 16.0 µs. On Intel the w8 median rose from
28.3 to 29.9 µs with MADs of 0.83 and 0.89 µs.
Width four moved from 29.1 to 29.7 µs and width
16 from 30.1 to 30.2 µs. The main gains are in
multilevel reconstruction.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.36 | 386708 | 137989 | 13312 |
| AMD Boost | 0.43 | 131100 | 20640 | 11776 |
| Intel Kiln | 4.16 | 407568 | 140284 | 19508 |
| Intel Boost | 0.50 | 167180 | 17348 | 13568 |

At width eight and n = 65,539, each single stage
made one aligned allocation of 524,312 bytes on
each CPU. Full decomposition, reconstruction and
each threshold mode made two allocations totaling
786,472 bytes per operation. The original inverse
required two full arrays, totaling 1,048,624 bytes.
Intel heaptrack recorded 174,281 allocation calls
over the complete reference driver including setup.
