# E341–E344 · Hexadecimal floating point

[Contracts and rounding proof](../hex-float.md) · [Boost checks](../references.md#boostcharconv-hexadecimal-floats) · [Mojo driver](../../benchmarks/hex_float.mojo)

## Evidence

At `faa7f50` the locked AMD wave passed formatting,
packaging, 3,606 cases, three standalone runners,
810 examples and all eight new package consumers.
Intel passed all 16 new tests, the four examples
as package consumers, and focused source checks.
AMD also ran the eight clients under AddressSanitizer
and generic x86-64. All eight compiled to AArch64
Linux objects. No Arm execution was available.
Separate negative builds reject width three,
binary16 formatting and unsigned integer parsing.

Direct Boost.Charconv formatting differed for 290
binary32 and 44 binary64 negative subnormals.
Handling the sign separately gave identical bytes
for 136,658 and 180,126 strings and agreement on
130,776 bounded-output records. Boost's hex parser
uses different exponent semantics, e.g. it returns
10 for `1p+1`. Its 131,078 signed integer records
matched. For binary exponents, an independent
Boost.Multiprecision search matched all 196,306
results including 5,820 range errors. See the
linked comparison for the exact adapter, separate
compilation diagnostic and ties-to-even check.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
the linked driver and the Boost adapter above. Pin
to CPU 3 on idle machines. Run three process pairs,
reversing the middle order, with two warmups and
seven timed batches in each process. Report median
ns per entire input set ± median absolute deviation.

* For n = 7, 257 and 4,099 restart the E341 recurrence
  at 20261230. Use the high word for binary32 and all
  bits for binary64. Replace an all-ones exponent by
  the preceding one. Time max(2,⌊8192/n⌋) sets per
  batch. Measure owned strings and bounded writes
  separately. Use the sign adapter and either construct
  a C++ string or write at offset one in a 66-byte buffer.
  Retain the output, length and edge characters.
* Prepare canonical inputs outside timing. For the
  overlapping hex integers use the E344 low-bit masks
  and alternating signs, all lower-case. Consume the
  parse length and low 16 result bits. Time binary
  exponents only on Kiln.
* For 257 long strings append 64, 512 or 4,096 zeros
  to `1.00000000000008`, then the parity digit of the
  zero-based index and `p+3`. Run max(1,⌊1024/zeros⌋)
  iterations per batch. These test a half-ulp tie
  versus a nonzero trailing digit. All shared checksums
  agreed in 4,158 total measurements.

The first rows use n = 4,099. The last uses 4,096
extra zeros. Widths count digit lanes.

| Set | AMD 1 | AMD 4 | AMD 8 | AMD Boost | Intel 1 | Intel 4 | Intel 8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Owned 32 | 76306 ± 255 | 65920 ± 420 | 66841 ± 270 | 43676 ± 260 | 279105 ± 612 | 285479 ± 7424 | 288823 ± 8452 | 49326 ± 366 |
| Owned 64 | 125374 ± 335 | 109710 ± 526 | 103221 ± 100 | 74858 ± 396 | 457303 ± 308 | 455313 ± 228 | 453266 ± 215 | 62932 ± 1084 |
| Write 32 | 33456 ± 14 | 26104 ± 25 | 26114 ± 20 | 30070 ± 346 | 38156 ± 298 | 32888 ± 779 | 32548 ± 632 | 42648 ± 1854 |
| Write 64 | 53356 ± 75 | 31918 ± 45 | 29344 ± 30 | 43160 ± 150 | 48062 ± 184 | 37170 ± 331 | 33598 ± 218 | 42408 ± 378 |
| Parse 32 | 50642 ± 290 | 51773 ± 330 | 52690 ± 246 | — | 56738 ± 286 | 59917 ± 421 | 62244 ± 378 | — |
| Parse 64 | 65660 ± 74 | 61898 ± 90 | 56496 ± 60 | — | 66543 ± 177 | 63047 ± 259 | 61335 ± 227 | — |
| Integers 64 | 41022 ± 15 | 41848 ± 76 | 41908 ± 240 | 196436 ± 1702 | 43885 ± 50 | 41470 ± 489 | 44164 ± 68 | 228604 ± 1822 |
| Long sticky | 394916 ± 241 | 199922 ± 331 | 78088 ± 220 | — | 345837 ± 495 | 245279 ± 131 | 115860 ± 92 | — |

Relative to `6045e1c`, recognizing canonical leading
digits directly, looking up scalar digits and skipping
all-zero groups beyond the retained prefix lowered
width-eight binary64 parsing from 71,088 to 56,496 ns
on AMD and 73,000 to 61,335 ns on Intel. The long
sticky case fell from 150,868 to 78,088 and 175,333
to 115,860 ns respectively. Bounded binary64 writes
benefit from digit groups on both CPUs. Owned
binary32 strings cost more than Boost on both,
particularly on Intel. The faster integer-only parsing
case says nothing about the differing exponent semantics.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.97 | 414320 | 92595 | 12800 |
| AMD Boost | 1.99 | 227088 | 186552 | 11776 |
| Intel Kiln | 3.04 | 438712 | 92513 | 19324 |
| Intel Boost | 6.06 | 303284 | 215935 | 13568 |

These are complete drivers with several specializations.
A separate aligned-allocation breakpoint probe on
both CPUs saw zero calls in signed largest-finite
formatting, bounded writes at offset one and short
and long parsing. The maximum finite text lengths
of 14 and 22 fit the pinned String inline capacity
of 23. Intel heaptrack recorded 219,309 allocations
across one complete C++ driver including setup and
owned strings. Raw logs are under
`profiling/blue1/dec29/{b86*,alloc86f*,arch86f,w86f,p34*}`.
