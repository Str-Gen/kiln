# E369–E372 · Circular transforms

[Contract](../circular-transforms.md) · [Boost.Math checks](../references.md#boostmath-circular-transforms) · [Mojo driver](../../benchmarks/circular_transforms.mojo)

## Evidence

At `302e912` the complete locked AMD wave passed
formatting, build, 3,701 reported cases, three
standalone runners, 838 examples and eight package
clients. Intel ran the focused Fourier sources and
the final package with 14 new cases and four examples.
All eight clients ran on generic x86-64 and under
AddressSanitizer on AMD and compiled to AArch64 Linux
objects. Arm execution is unverified.

Across all widths the long-double Boost.Math
compositions agreed within the prespecified bounds on
1,613,888 output values. The largest error relative to
the input scale was 5.45×10⁻¹⁶ for energy. The final
SIMD changes preserved the entire native dumps of
these panels and the earlier real FFT and linear
convolution panels. Native checks cover lag direction,
signed wrap, unequal lengths, zero inputs, Parseval,
an overflowing unscaled square, invalid samples in
each position and reuse after failure.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs, two warmup
batches and seven measured batches per process.
Use lengths 16, 257, 1000, 1024, 4093 and 8192.
Use the E369 sequences with s = 0 and two borrowed
Mojo spans offset by one element. Take
max(2,8192 div n) calls per batch. For each array,
keep all outputs and add the integer part of
32·abs(output[n div 3])+0.375 to the checksum.
All shared checksums agreed over 6,300 measurements.

* Price construction separately for a circular plan
  or a length-n Boost complex plan, keeping the plan
  and consuming the period. Internal layouts differ.
  Subsequent times use prepared plans and caller buffers.
* For cyclic and lag products use the [E369 and E370
  compositions](../references.md#boostmath-circular-transforms)
  with double components. Use the same input copies
  and lag convention at each call. Boost uses two
  forward complex transforms and an inverse. Kiln
  uses the packed square and a final fold as needed.
* Linear correlation uses lengths n−m+1 and m,
  where m = min(65,n div 2). Use the first samples
  of each factor and pad to the next power of two.
* For energy use Boost's double-component real FFT
  and weight the half-spectrum squared norms directly.
  Its real input is contiguous from the first element.
  The Boost adapters assume the generated finite
  inputs are safe. Kiln includes range checking.

Median ± MAD in ns per operation follow.

| Operation and n | AMD w1 | AMD w8 | AMD Boost | Intel w1 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Plan 4093 | 17376 ± 50 | 16715 ± 15 | 193458 ± 426 | 18568 ± 112 | 14316 ± 128 | 260455 ± 2338 |
| Plan 8192 | 17402 ± 70 | 16740 ± 26 | 67456 ± 120 | 18724 ± 106 | 14266 ± 74 | 58582 ± 284 |
| Cyclic 16 | 103 ± 1 | 78.26 ± 1.56 | 81.41 ± 0.12 | 124 ± 3 | 82.00 ± 0.18 | 86.90 ± 2.93 |
| Cyclic 4093 | 135044 ± 276 | 48048 ± 445 | 172946 ± 566 | 158143 ± 1044 | 50940 ± 220 | 262192 ± 740 |
| Cyclic 8192 | 139651 ± 316 | 48919 ± 500 | 87112 ± 170 | 166944 ± 308 | 50852 ± 162 | 131295 ± 240 |
| Lag 4093 | 136506 ± 426 | 48894 ± 811 | 173752 ± 531 | 157639 ± 262 | 50756 ± 286 | 262995 ± 1616 |
| Lag 8192 | 141434 ± 330 | 50606 ± 2248 | 87212 ± 110 | 166802 ± 832 | 51094 ± 93 | 131824 ± 226 |
| Linear 8192 | 136756 ± 206 | 47597 ± 216 | 90642 ± 230 | 158120 ± 1222 | 49601 ± 157 | 134235 ± 1004 |
| Energy 4093 | 139246 ± 416 | 49234 ± 436 | 57982 ± 70 | 161656 ± 675 | 56844 ± 346 | 88789 ± 612 |
| Energy 8192 | 31508 ± 60 | 19570 ± 80 | 15739 ± 10 | 44768 ± 105 | 24296 ± 51 | 24238 ± 107 |

Relative to `27cb563`, using vector peak checks,
normal rescaling and paired energies at w8 cut the
8192-point cyclic median from 64.0 to 48.9 µs on
AMD and 83.4 to 50.9 µs on Intel. The corresponding
energy medians fell from 27.8 to 19.6 µs and 41.3
to 24.3 µs. At this length Boost energy remained
faster on AMD and was very close on Intel.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.91 | 395636 | 166414 | 12544 |
| AMD Boost | 1.30 | 206360 | 101657 | 11776 |
| Intel Kiln | 5.46 | 426132 | 171829 | 19664 |
| Intel Boost | 2.68 | 255620 | 93922 | 13568 |

At n = 8192 and width eight on each CPU, a periodic
plan requested four aligned allocations totaling
262,144 bytes. All four prepared operations wrote
caller buffers without allocation. An owned periodic
correlation requested one additional 65,536-byte
result. Intel heaptrack recorded 106,193 allocation
calls across the entire Boost driver, including
construction, reporting and work arrays.
