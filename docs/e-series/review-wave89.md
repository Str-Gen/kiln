# E353–E356 · Affine image sampling

[API and invariants](../image-sampling.md) · [Boost.GIL checks](../references.md#boostgil-affine-image-sampling) · [Mojo driver](../../benchmarks/image_sampling.mojo)

## Evidence

At `03bf8e2` AMD passed the complete locked wave
with formatting, build, 3,646 reported cases,
three standalone runners, 822 examples and eight
package clients. Intel passed focused source
checks and the final package build with all 14
new cases and four examples. The eight clients
also passed generic x86-64 and AddressSanitizer
runs on AMD and compiled to AArch64 Linux objects.
Arm execution is unverified. Negative compilation
probes reject width three and an invalid sampler.

The dyadic panels agreed on 835,110 mapped
coordinates, 319,662 points per sampling policy
and 374,544 output bytes. Kiln rejected the
79 singular matrices. A separate set of twelve
adjacent-half tests exposed two differences in
GIL's nearest-neighbor rounding. Kiln follows
the mathematical footprint on both sides of zero.
The [reference notes](../references.md#boostgil-affine-image-sampling)
give the exact inputs.

To check the optimized paths against `3fab7dc`,
use 16,384 maps from signed 32-bit draws with the
E353 recurrence. Alternate divisors 1,000,000,007
and 2^30, including integer and eighth-grid
translations. Use a bottom-up 141×41 view with
stride −149 and output widths 0–149, heights 0–12.
Compare inversion on three basis points and hash
both grayscale results after checking all five
widths against the scalar arrays. All 81,920
records were identical.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction)
on CPU 3, three process pairs in alternating order
and seven batches after two warmups per process.
The 3,864 measurements agreed on every corresponding
checksum. Report nanoseconds per operation as
median ± MAD. Intel had two timing clusters on
several larger images.

* Cycle 1,024 inversions per batch over the eight
  dyadic maps in the driver. Consume the translated
  origin. Boost uses ordinary binary64 inversion.
  Kiln certifies the short path with error-free
  transformations and retains the exact fallback.
* Use 9×5, 129×65 and 513×257 flipped source views
  with seven padding bytes per row. Reset the E353
  seed for each image, using the high byte of
  successive states in logical row order. Time
  max(2, 32768 div pixel count) same-size owned
  outputs including background 73. Keep each
  image and sum the first, central and last bytes.
  Use the driver's integer shift, subpixel shift and
  shear with the two GIL samplers and `resample_pixels`.
  Nearest maps byte pixels directly. Preserve
  fractional intensities for bilinear sampling with
  a lazy conversion from byte to unscaled double,
  an intermediate double image and a final add-half
  and truncate pass. Kiln fuses this conversion.

| Work | AMD scalar | AMD w8 | AMD Boost | Intel scalar | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Inverse | 11.46 ± 0.01 | — | 3.20 ± 0.11 | 13.40 ± 0.31 | — | 1.79 ± 0.05 |
| Small bilinear shear | 328 ± 4 | 174 ± 0 | 174 ± 0 | 385 ± 1 | 284 ± 1 | 173 ± 0 |
| Medium bilinear shear | 55527 ± 27 | 13404 ± 6 | 29989 ± 60 | 68292 ± 39 | 35001 ± 38 | 32939 ± 154 |
| Large nearest shift | 429324 ± 280 | 3285 ± 15 | 161509 ± 100 | 551251 ± 1484 | 6208 ± 41 | 175742 ± 418 |
| Large bilinear shift | 869028 ± 226 | 3225 ± 20 | 480180 ± 836 | 1069891 ± 1296 | 6106 ± 80 | 528028 ± 3511 |
| Large nearest subpixel | 431191 ± 200 | 72790 ± 130 | 158955 ± 130 | 557271 ± 458 | 266702 ± 324 | 173364 ± 634 |
| Large bilinear subpixel | 874386 ± 306 | 177027 ± 271 | 483114 ± 952 | 1073799 ± 1340 | 513836 ± 590 | 541117 ± 9500 |
| Large nearest shear | 426864 ± 225 | 79530 ± 165 | 162386 ± 200 | 551879 ± 461 | 283449 ± 304 | 174295 ± 508 |
| Large bilinear shear | 858271 ± 326 | 187072 ± 220 | 473460 ± 236 | 1061456 ± 3010 | 529004 ± 1885 | 535164 ± 13921 |

Relative to the original width-eight implementation,
large bilinear shear fell from 948 to 187 µs on
AMD and from 3,292 to 529 µs on Intel. The largest
gain comes from reducing integer shifts to clipped
row copies. Boost still wins on Intel nearest shear
and on these simple inversions. Certified inversion
reduced Kiln's own cost from 2,694 to 11 ns on AMD
and from 2,403 to 13 ns on Intel.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.10 | 415916 | 111706 | 12032 |
| AMD Boost | 0.66 | 230952 | 17050 | 11776 |
| Intel Kiln | 3.64 | 426384 | 119874 | 19616 |
| Intel Boost | 0.93 | 304772 | 15423 | 13564 |

On both CPUs, breakpoints on the Mojo runtime
aligned allocator showed one 8,385-byte output
for each medium-width image probe at w8 (shear
for both policies and bilinear integer shift).
The shear inverse required no such allocation.
The fallback for (0.1,0.2,0.3,1.3,2.1,3.8) made
336 calls requesting 4,344 bytes. Intel heaptrack
saw 59,385 allocation calls across the entire C++
driver including setup and reporting.
