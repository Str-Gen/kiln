# E257–E260 · Alternative expansions and quadrature

[Contracts and analysis](../alternative-quadrature.md) · [Digit panels](../references.md#boostmath-digit-expansions) · [Integration panels](../references.md#boostmath-square-and-box-integration) · [Driver](../../benchmarks/alternative_quadrature.mojo)

The compile-time digit rule shares ownership, cap semantics and exact
prefix reduction. Only Lüroth exposes cylinders. A 64-bit path handles
small remainders and part or all of a prefix before promotion. The
square integrator shares one ordered nested rule across scalar and
SIMD callbacks. The stochastic rule reuses exact sum and product bins
and rounds standard errors with a guarded integer square root.

Tests include independent forward sums, signed boundaries, improper
fractions, exact termination and periodic prefixes. Integration tests
trace callbacks, consumption after failure, nested node reuse, budgets,
rough integrands and extreme moments. The eight clients passed AMD
generic x86-64 and AddressSanitizer runs and AArch64 Linux object
compilation. Arm execution remains unverified. Separate compile probes
check digit borrow lifetimes, cylinder availability, unsupported widths
and zero dimension.

The frozen AMD suite passed 3,179 tests, three standalone runners,
726 examples and eight package consumers. Intel passed the four
focused runners and examples from source and package. Together
the four final runners contain 27 tests.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction) with
`benchmarks/alternative_quadrature.mojo` and Boost revisions linked
above. Pin each process to CPU 3 on idle hosts. Use three processes
per driver, alternating order, two warmups and seven timed batches
in each. Keep and dispose of outputs in the measured iteration.

* For n = 3, 7, 17, 31 expand 1−2⁻ⁿ and separately reconstruct the
  full prefix of an already expanded input, 512 iterations each.
  Consume the digit count or sum of numerator and denominator bit
  lengths. Boost.Math produces the same digits on this panel in
  signed machine words. For the prefix fold those digits forward
  into Boost.Multiprecision integers and construct a reduced
  `cpp_rational`. Kiln owns arbitrary-precision digits throughout.
* Integrate exp(−kx)exp(−ky) for k = 1, 4, 8, 16 as in the
  integration panel, 12 calls per batch. Consume values rounded in
  units of 10⁻⁹. Compare scalar callbacks and widths 1, 2, 4 and 8.
  The Boost.Math rule differs in order, number of nodes and stopping
  criterion. At k = 16 Kiln used 16,129 points and Boost used 2,197.
* Use 16, 256, 4,096 and 65,536 points for x+y² in the unit box.
  Include initialization with seed 20261230+i for iteration i from
  zero through max(2,⌊32768/n⌋)−1. Use the fixed-work Boost.Random
  and quad-precision replay. The asynchronous Boost.Math poller
  has a different budget and is compared statistically only.
  Sum the next word and both outputs rounded in units of 10⁻⁹.

## Measurements

All 2,688 measured batches had matching checksums where comparable.
Selected medians and median absolute deviations in ns per operation
follow. AMD is a Threadripper PRO 9955WX with AVX-512, Intel a Core
Ultra 7 255H with AVX2. Results describe these inputs and builds.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Engel 31 | 624 ± 7 | 198 ± 0.4 | 562 ± 27 | 168 ± 0.4 |
| Engel prefix 31 | 133 ± 0.6 | 124 ± 0.7 | 139 ± 4 | 156 ± 0.2 |
| Lüroth 31 | 635 ± 6 | 333 ± 0.2 | 559 ± 8 | 226 ± 0.2 |
| Lüroth prefix 31 | 160 ± 0.8 | 127 ± 4 | 181 ± 5 | 160 ± 1 |
| Square 16 scalar | 154,392 ± 319 | 10,685 ± 26 | 423,265 ± 4,862 | 9,923 ± 12 |
| Square 16 width 4 | 122,013 ± 304 | — | 342,658 ± 5,409 | — |
| Box 16 | 2,747 ± 2 | 2,479 ± 4 | 5,897 ± 36 | 2,545 ± 35 |
| Box 65,536 | 1,782,472 ± 772 | 6,416,667 ± 4,157 | 3,788,517 ± 63,167 | 13,947,989 ± 273,624 |

Width four reduced square time on both machines. Width eight at
k = 16 took 144 and 352 µs respectively. The reduced Boost rule
remained faster. For the box, exact finalization is relatively
expensive on short inputs. The fixed-bin updates cost less than
quad-precision arithmetic per observation on the larger panel.

The Mojo driver took 2.34 and 4.73 s to build on AMD and Intel,
with 101,921 and 103,390 text bytes and peak timed RSS 12,032 and
19,392 KiB. GCC 16.2 diagnosed a potential overread in an inlined
Boost integer resize. The same adapter with GCC 13.3 at `-O1` under
AddressSanitizer and UndefinedBehaviorSanitizer passed with matching
checksums.

Before the word path, Lüroth prefix recovery at n = 31 took 2,577
and 2,298 ns on AMD and Intel. In a separate GDB trace of
`KGEN_CompilerRT_AlignedAlloc` on both hosts this went from 162
requests to eight (44 bytes). Engel prefix recovery dropped from 68
to seven (28 bytes). Construction dropped from 101 to 41 requests
for Engel and 134 to 42 for Lüroth. A scalar k = 16 square used
seven buffers totaling 170,744 bytes. A box with seed 20261230 and
65,536 points used 30 requests totaling 4,076 bytes.
