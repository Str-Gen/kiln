# E301–E304 · Decimal special values

[Contracts and proofs](../decimal-special.md) · [Boost.Decimal panels](../references.md#boostdecimal-special-values) · [Driver](../../benchmarks/decimal_special.mojo)

## Evidence

Checked 34,310 representations, 75,274 classifications,
209,764 pairs and 91,525 arithmetic results. All signs, kinds,
diagnostics and scales agreed in the representation panel.
All classifications and all partial numeric comparisons agreed.
The independent ordering table covers both zero signs, scale
ties, NaN kinds and diagnostics. The Boost non-strict predicate
differed on 5,360 NaN pairs. For arithmetic, 108 fused quiet
NaNs differed in diagnostics. See [the precise
cases](../references.md#boostdecimal-special-values). Preserve
the documented native order and propagation rules. Outside
those cases the comparison records agreed exactly.

Tests include single-class runs around count-field boundaries,
misaligned starts, every supported width, exact cancellation,
tiny signed fused residuals and all positions of signaling NaNs.
Width three failed compilation. After the layout change, replaying
all 410,873 records gave byte-identical native results.

At `ed461a8` AMD passed 3,409 reported cases, three standalone
runners, 770 examples and eight package consumers. Intel passed
the four source runners and examples plus all eight package
consumers. The four runners contain 21 cases. All clients passed
generic x86-64 and AddressSanitizer on AMD and compiled to
AArch64 Linux objects. Arm execution remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction),
substituting `benchmarks/decimal_special.mojo` and the Boost.Decimal
headers and environment above. Run three pairs of single-threaded
processes pinned to CPU 3, external first only for pair two.
Use two warmup batches and seven measured batches per process.
The tables report median ± median absolute deviation across
21 batches in **ns per complete pass**. All 2,100 checksums
agreed by workload, size, iteration count and sample.

Reset the [E301 generator](../references.md#boostdecimal-special-values)
to 20261230 per array. For state u, use c = u mod 10¹⁶, exponent
(u shifted right 12) mod 768 minus 398 and the top bit as sign.
This gives the finite array. For mixed data take k = (u shifted
right 37) mod 16. Override values as follows, retaining sign.

| k | Value |
|---|---|
| 0 | Zero at the generated exponent |
| 1 | Infinity |
| 2, 3 | Quiet, signaling NaN with c mod 10¹⁵ as payload |
| 4, 5 | Magnitude (c mod 10¹⁵) × 10⁻³⁹⁸ |
| 6–15 | Original finite value |

Count n elements at offset one with max(1, floor(131072/n))
passes per batch. Consume all six counts with coefficients
1, 3, 5, 7, 11, 13 in order of zero, subnormal, normal, infinity,
quiet and signaling. Use `fpclassify` and `issignaling` and six
counters in C++. Kiln stores the class at construction. The
reference decodes the decimal representation during classification.

For all other operations use 4,099 pairs and eight passes per
batch. Draw two successive states u, v per pair from the reset
generator. Use the mixed pair for numeric comparison and
arithmetic. From u also form a signed coefficient of magnitude
u mod 10¹⁵ with exponent (u shifted right 12) mod 767 minus 397.
Time constructing this finite value separately from prepared
coefficients and exponents, retaining each result and consuming
its sign. For total comparison, use this value against a finite
value from v, replacing the latter at every fourth index from
zero by the former with ten times the coefficient and an exponent
one lower. Compare by non-strict total order. For numeric order
use −1, 0, 1 or 2 for unordered. Sum the comparison results.

Use the extra finite value as the fused addend. Hold arithmetic
results live and consume sign + 2 × infinite + 4 × NaN.
Separately compare the normalized full fields of both 131,075
element arrays and each input to total comparison, both
comparison results and all four arithmetic results per pair.
All 1,155,174 fields agreed on AMD.

## Results

| AMD | Width 1 | Width 2 | Width 4 | Width 8 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Finite 31 | 8.87 ± 0.01 | 9.60 ± 0.01 | 7.22 ± 0.02 | 7.00 ± 0.01 | 7.04 ± 0.00 | 27.54 ± 0.02 |
| Finite 4099 | 992 ± 2 | 972 ± 1 | 569 ± 6 | 466 ± 1 | 445 ± 1 | 4120 ± 58 |
| Finite 131075 | 31578 ± 121 | 33570 ± 270 | 22284 ± 171 | 18989 ± 200 | 18308 ± 60 | 186281 ± 5058 |
| Mixed 31 | 8.87 ± 0.01 | 9.61 ± 0.01 | 7.21 ± 0.02 | 7.00 ± 0.01 | 7.05 ± 0.00 | 28.98 ± 0.04 |
| Mixed 4099 | 992 ± 1 | 972 ± 1 | 574 ± 2 | 469 ± 6 | 446 ± 2 | 4097 ± 60 |
| Mixed 131075 | 32098 ± 99 | 33281 ± 41 | 22714 ± 70 | 19129 ± 420 | 18578 ± 110 | 612284 ± 2413 |

| Intel | Width 1 | Width 2 | Width 4 | Width 8 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Finite 31 | 14.97 ± 1.24 | 16.34 ± 2.54 | 15.20 ± 2.49 | 11.96 ± 1.72 | 15.34 ± 2.19 | 50.63 ± 7.53 |
| Finite 4099 | 1015 ± 41 | 986 ± 44 | 717 ± 18 | 615 ± 24 | 777 ± 29 | 6379 ± 527 |
| Finite 131075 | 34902 ± 130 | 31388 ± 55 | 26902 ± 41 | 19846 ± 405 | 24249 ± 205 | 201216 ± 1484 |
| Mixed 31 | 13.41 ± 0.64 | 13.50 ± 1.78 | 10.39 ± 0.73 | 9.79 ± 0.47 | 12.56 ± 1.73 | 35.92 ± 1.75 |
| Mixed 4099 | 977 ± 3 | 970 ± 24 | 760 ± 62 | 592 ± 1 | 760 ± 11 | 3615 ± 227 |
| Mixed 131075 | 38414 ± 3697 | 31332 ± 302 | 26925 ± 138 | 19522 ± 225 | 24196 ± 188 | 543368 ± 2946 |

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Construct | 5230 ± 8 | 6087 ± 1 | 4790 ± 50 | 15634 ± 317 |
| Total | 8295 ± 6 | 17963 ± 14 | 7995 ± 32 | 28138 ± 644 |
| Numeric | 7330 ± 8 | 13012 ± 40 | 7106 ± 13 | 22250 ± 3716 |
| Add | 16293 ± 10 | 10984 ± 4 | 25886 ± 355 | 14358 ± 1866 |
| Multiply | 28636 ± 20 | 25724 ± 6 | 34308 ± 864 | 45462 ± 577 |
| Divide | 33427 ± 21 | 26382 ± 6 | 45652 ± 408 | 58419 ± 595 |
| Fuse | 59347 ± 94 | 40879 ± 14 | 66688 ± 242 | 73863 ± 854 |

At `701ad0d` scalar classification of 131,075 mixed values
took 397,901 ± 1,713 ns on AMD and 499,063 ± 2,245 ns on Intel.
The fastest previous SIMD width was two, at 160,833 ± 110 ns
and 118,935 ± 526 ns respectively. Finite-only inputs favored
the old scalar path over its SIMD alternatives. Storing the class
and packing the counts improved both input families. The fastest
measured width on large mixed arrays was 16 on AMD and 8 on
Intel. The scalar implementation shares the packed algorithm.

This shifts some cost into constructing a value. The original
construction passes took 4,206 ± 8 ns and 4,047 ± 2 ns. Addition
also rose from 14,964 ± 8 ns and 20,095 ± 175 ns respectively.
On AMD Boost was faster for all four arithmetic operations.
Choose the extended representation for explicit sign, order
and diagnostic behavior. Use finite Decimal64 for calculations
where range failures should raise.

## Memory and builds

The class byte replaces the kind byte. Both layouts occupy
16 bytes on both CPUs. Separate GDB probes observed no
`KGEN_CompilerRT_AlignedAlloc` calls during construction,
classification at all widths, comparisons or arithmetic over
finite and special inputs. These use a fixed stack array.
Intel heaptrack saw 92 allocations in the external process
including input construction. The previous native driver
text sizes were 71,379 bytes on AMD and 73,672 on Intel.
Single builds including all widths follow.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.74 | 388504 | 63716 | 13056 |
| AMD Boost | 2.63 | 368792 | 65614 | 11776 |
| Intel Kiln | 2.68 | 410120 | 65265 | 23388 |
| Intel Boost | 6.12 | 443628 | 74265 | 13568 |
