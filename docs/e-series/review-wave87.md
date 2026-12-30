# E345–E348 · Image derivatives

[Contracts](../image-derivatives.md) · [GIL comparison](../references.md#boostgil-image-derivatives) · [Mojo driver](../../benchmarks/image_derivatives.mojo)

## Evidence

At `ddde38d` AMD passed the locked wave including
formatting, packaging, 3,619 cases, three standalone
runners, 814 examples and all eight new package
consumers. Intel passed the focused source checks,
then all 13 new cases and four examples as package
consumers on the final tree. AMD also ran the eight
clients with AddressSanitizer and generic x86-64.
AArch64 Linux objects compiled. Arm execution is
unverified. Negative builds rejected width three
for the stencil and response.

At widths 1, 2, 4, 8 and 16, Boost.GIL and Kiln
agreed on all 474,768 signed gradient fields,
712,152 second differences and 949,536 binary64
Hessian response encodings. For the 949,536 Harris
scores, the binary32 GIL calculation fell within
the stated tolerance in every case. The largest
difference divided by the squared mean trace was
below 3.89×10^−8 where that trace was positive.
Both optimized paths replayed the full response
panels, with byte-identical native results.
Direct sums check all border modes independently.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3 on idle machines and the linked driver. Run
three process pairs reversing the middle order,
discard two warmups and measure seven batches per
process. Report median ns per image ± median
absolute deviation. Use 9×7, 129×65 and 513×257
gray images at offset one with five padding bytes
per row. Restart the E345 recurrence from 20261230
at each shape and use the high bit for every pixel.
Run max(2,⌊65536/pixels⌋) iterations per batch.

Time new gradient planes, new second derivatives
of existing gradients, determinants of existing
second derivatives and Harris responses of existing
gradients separately. Include allocation, disposal
and all normalization. Retain each result and sum
its central signed entries or consume the high
word of the central binary64 score. The GIL path
uses a matching interleaved byte view, signed
16-bit derivative planes and the unit kernels
from the reference procedure. For Harris include
tensor formation, scoring and conversion into a
normalized double-channel image. Use k = 1/16.
With one-bit pixels |dx|,|dy| ≤ 4. Over at most
49 samples, each tensor sum has magnitude ≤ 784
and the trace ≤ 1,568. Its square is below 2^24.
The score is an exact multiple of 1/16 in binary32
before the common binary64 division. All shared
checksums agreed in 5,040 measurements.

Results for 513×257 follow. Numbers in row labels
are radii. The scalar baseline uses one lane.

| Work | AMD 1 | AMD 8 | AMD 16 | AMD GIL | Intel 1 | Intel 8 | Intel 16 | Intel GIL |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Gradient | 149200 ± 3560 | 29424 ± 35 | 18898 ± 90 | 2452984 ± 1396 | 132902 ± 247 | 31124 ± 129 | 23283 ± 164 | 2380328 ± 24596 |
| Second | 175134 ± 1312 | 50296 ± 3400 | 35568 ± 125 | 4153977 ± 711 | 178334 ± 245 | 46900 ± 161 | 40324 ± 550 | 3608739 ± 19876 |
| Det 0 | 78734 ± 660 | 19390 ± 356 | 21292 ± 190 | 278430 ± 731 | 78132 ± 68 | 23956 ± 138 | 23814 ± 47 | 261590 ± 2014 |
| Det 1 | 224414 ± 506 | 82740 ± 366 | 89976 ± 440 | 1278530 ± 310 | 302882 ± 686 | 201356 ± 1432 | 199294 ± 930 | 1310622 ± 99152 |
| Det 3 | 217558 ± 816 | 101128 ± 466 | 98203 ± 520 | 5986508 ± 1172 | 283130 ± 588 | 259068 ± 602 | 247598 ± 619 | 13375764 ± 14394 |
| Harris 0 | 110467 ± 982 | 21422 ± 466 | 22184 ± 336 | 518102 ± 1022 | 166332 ± 484 | 46288 ± 216 | 44382 ± 99 | 926146 ± 11095 |
| Harris 1 | 271625 ± 440 | 89530 ± 296 | 83956 ± 721 | 924200 ± 856 | 307582 ± 447 | 246327 ± 470 | 248925 ± 475 | 2949084 ± 11216 |
| Harris 3 | 272116 ± 1993 | 104192 ± 321 | 99274 ± 410 | 2997020 ± 2624 | 305446 ± 460 | 306802 ± 752 | 286531 ± 386 | 7910534 ± 40064 |

Relative to `e9109bc`, direct width-eight pointwise
determinants improved from 221,870 to 19,390 ns on
AMD and 243,524 to 23,956 ns on Intel. The three-column
path improved both CPUs. Wider integer prefix scans
have a tradeoff. At radius three AMD determinant and
Harris times fell from 216,797 and 239,998 to
101,128 and 104,192 ns. Intel rose from 238,338
and 259,267 to 259,068 and 306,802 ns. An extra
locked run with frequency sampling confirmed this
direction at 240,830 and 260,931 versus 259,088 and
306,527 ns. Intel frequently switched between about
2,300 and 5,100 MHz. Absolute values for that host
can vary substantially, especially across processes.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.62 | 388024 | 121015 | 14080 |
| AMD Boost | 0.83 | 239628 | 33329 | 11776 |
| Intel Kiln | 4.67 | 418084 | 132260 | 21664 |
| Intel Boost | 1.41 | 294360 | 29471 | 13564 |

These are complete drivers with multiple widths.
Separate breakpoint probes on both hosts at 129×65
recorded two aligned allocations totaling 33,540 bytes
for gradients, three totaling 50,310 for Hessians,
one of 67,080 for pointwise scores and two totaling
70,176 for a nontrivial box. The workspace is exactly
three 129-element Int64 rows. Intel heaptrack recorded
321,047 allocations for a complete GIL process with
all timed and setup paths. Raw logs are under
`profiling/blue1/dec29/{w87s,b87*,arch87*,alloc87s*,freq87*,p34[5-8]*,direct*,scan34*}`.
