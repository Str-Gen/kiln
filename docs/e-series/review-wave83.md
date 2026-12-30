# E329–E332 · Fourier transforms

[Contracts and proofs](../fourier-transforms.md) · [Boost.Math panels](../references.md#boostmath-fourier-transforms) · [Native driver](../../benchmarks/fourier.mojo)

## Evidence

All four widths passed the long-double comparison for
442,392 complex forward bins, 442,392 complex inverse
samples, 222,516 real-input bins, 442,392 recovered
real samples and 506,588 convolution coefficients.
The worst component errors after scaling by the input
norm were below 4×10⁻¹⁶ on those panels. Native tests
also check direct sums, Parseval, endpoint constraints,
phase order, scale separation, reused scratch, buffer
offsets and failure before a destination write. A
separate build rejected width 16.

At `ac6a69a` the full locked AMD wave passed 3,554 cases,
three standalone runners, 798 examples and eight new
package consumers. Intel passed the four focused suites
and examples across the commits, a final repeat of all
17 cases from source and all eight final package clients.
All eight passed generic x86-64 and AddressSanitizer
on AMD and compiled to AArch64 Linux objects. Arm
execution remains unverified.

## Reproduction

Use the [wave 59 hosts and builds](review-wave59.md#reproduction),
the linked driver and the [pinned FFT header](../references.md#boostmath-fourier-transforms).
For timing, use double precision in both languages.
Use the E329 input formulas at s = 0 for n = 16, 257,
1000, 1024, 4093 and 8192. Three process pairs on
CPU 3, C++ first in pair two. Discard two warmup
batches, then time seven batches of max(2, floor(8192/n))
iterations. Report median ± median absolute deviation
in ns per operation over 21 samples.

* Plan includes complex plan construction and disposal.
  Retain the plan and return its length. All other
  operations reuse their plan and output buffers.
* For forward and inverse use disjoint complex input
  and output. For real use the real inputs and the
  half spectrum. Recover transforms that half spectrum
  back to n samples. Boost has no corresponding public
  half-spectrum inverse in this header.
* For a product of length n take the first n−m+1 real
  parts and the first m imaginary parts, m = min(65,
  floor(n/2)). Prepare a capacity-n plan. Use the
  two-forward, one-inverse procedure of E332 for Boost,
  including input padding and output extraction. The
  Kiln plan uses the packed square and includes input
  checks and scaling.
* Retain the complete result and consume one value at
  floor(n/3). Use the real part for complex forward and
  the imaginary part for complex inverse or real forward.
  Keep the integer part of 32 times the absolute value
  plus 0.375. All 5,796 samples matched their comparison
  groups. The accuracy panels separately read every value.

## Measurements

| Operation | AMD 1 | AMD 4 | AMD 8 | AMD Boost | Intel 1 | Intel 4 | Intel 8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Plan 257 | 9330 ± 55 | 6517 ± 10 | 6700 ± 23 | 10059 ± 33 | 9595 ± 90 | 5899 ± 21 | 6016 ± 24 | 9279 ± 31 |
| Plan 8192 | 17392 ± 36 | 16766 ± 25 | 17101 ± 30 | 67662 ± 106 | 18572 ± 42 | 14841 ± 48 | 14254 ± 93 | 58718 ± 822 |
| Forward 16 | 72.41 ± 0.10 | 53.99 ± 0.14 | 58.58 ± 0.51 | 17.84 ± 0.02 | 113 ± 13 | 77.71 ± 7.42 | 70.14 ± 0.32 | 18.10 ± 0.07 |
| Forward 257 | 10138 ± 11 | 4371 ± 27 | 4544 ± 53 | 3394 ± 1 | 11561 ± 96 | 4801 ± 30 | 5130 ± 3 | 4137 ± 14 |
| Forward 1000 | 22625 ± 68 | 10588 ± 60 | 10590 ± 73 | 3166 ± 4 | 26574 ± 88 | 12090 ± 52 | 12507 ± 7 | 3748 ± 2 |
| Forward 1024 | 5572 ± 9 | 3115 ± 5 | 3118 ± 10 | 2295 ± 1 | 7260 ± 11 | 4204 ± 15 | 4325 ± 11 | 3055 ± 2 |
| Forward 4093 | 138098 ± 336 | 53105 ± 180 | 52258 ± 321 | 58038 ± 50 | 163144 ± 832 | 63790 ± 124 | 60963 ± 62 | 85304 ± 134 |
| Forward 8192 | 71408 ± 115 | 32579 ± 280 | 31392 ± 191 | 25518 ± 20 | 89204 ± 345 | 44586 ± 380 | 42959 ± 36 | 37246 ± 78 |
| Inverse 8192 | 73922 ± 136 | 34678 ± 126 | 34297 ± 220 | 29580 ± 20 | 92325 ± 146 | 47889 ± 321 | 46897 ± 66 | 45638 ± 176 |
| Real 8192 | 34182 ± 85 | 25929 ± 80 | 25769 ± 80 | 14968 ± 20 | 51098 ± 58 | 39534 ± 102 | 39268 ± 50 | 19834 ± 25 |
| Recover 8192 | 31782 ± 90 | 23526 ± 60 | 23235 ± 70 | — | 45335 ± 71 | 33804 ± 170 | 33516 ± 123 | — |
| Product 257 | 4769 ± 13 | 2331 ± 4 | 2487 ± 7 | 4090 ± 10 | 5457 ± 7 | 2476 ± 2 | 2658 ± 2 | 4912 ± 24 |
| Product 8192 | 141204 ± 310 | 58068 ± 56 | 58964 ± 216 | 91278 ± 180 | 167086 ± 1029 | 69702 ± 109 | 66584 ± 299 | 131241 ± 248 |

Relative to `d315eff`, eliminating the two internal
permutations at width eight reduced the 4,093-point
forward median from 95,444 to 52,258 ns on AMD and
104,610 to 60,963 ns on Intel. Restoring order in
four-bin stores on the 8,192-point transform reduced
the corresponding medians from 52,390 to 31,392 ns
and from 61,765 to 42,959 ns. The packed product also
benefits from omitting permutations.

Boost's mixed radices have a substantial advantage
on length 1,000, where Kiln pads a convolution to
2,048. Boost also takes less time for the measured
8,192-point real forward and complex forward calls.
The direction reverses for the 4,093-point complex
transform and the large product with the stated
algorithms. No one width wins consistently.

## Storage

Repeat the allocator probe at n = 257 and width four.
The complex and odd real plans each made eight requests
totaling 53,264 bytes. The convolution plan made four
totaling 16,384 bytes. On both hosts three repetitions
of complex forward into a disjoint buffer, in-place
inverse, real forward and inverse into supplied buffers
and the 193-by-65 product into supplied storage made no
allocation calls. The list-returning complex forward,
real forward and inverse and product together made
four requests for 10,288 bytes. Intel heaptrack reported
106,181 allocations and 1.85 MB peak heap for the whole
Boost driver including repeated construction. Builds
include all timing code and measured widths.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.30 | 401804 | 144138 | 12800 |
| AMD Boost | 1.25 | 206476 | 95888 | 11776 |
| Intel Kiln | 3.99 | 404748 | 149717 | 19652 |
| Intel Boost | 2.61 | 253260 | 88905 | 13568 |
