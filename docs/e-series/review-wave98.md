# E389–E392 · Positive stream means

[Contract](../positive-means.md) · [Boost checks](../references.md#boostaccumulators-positive-means) · [Driver](../../benchmarks/positive_means.mojo)

## Evidence

At `91f0d6e` the locked AMD wave passed formatting,
build, 3,771 reported cases, three standalone runners,
858 examples and eight package clients. Intel ran the
focused source tests, examples and build, then 13 cases
and four examples against the optimized package.
All eight clients passed generic x86-64 and
AddressSanitizer runs on AMD and compiled to AArch64
Linux objects. Arm execution remains unverified.

Across scalar inserts and widths 1, 2, 4, 8 and 16,
all 98,304 results agreed with the transformed long
double Boost.Accumulators model within relative error
5×10⁻¹³ plus three subnormal steps. The largest observed
relative errors stayed below 9.81×10⁻¹⁴ for geometric means,
3.24×10⁻¹⁶ for harmonic means, 2.00×10⁻¹³ for weighted
geometric means and 2.69×10⁻¹⁶ for weighted harmonic
means. Rerunning the panels after adding the bounded
block path preserved these bounds.

Native checks use independent products, rational
reciprocals and replicated samples. They cover empty
streams, zero mass, invalid updates with rollback,
count overflow, split streams, misaligned tails,
transitions between scaling paths, and weights or
samples at the ends of the binary64 range.

## Method

Use the [wave 59 configuration](review-wave59.md#reproduction)
on CPU 3, three alternating process pairs, two warmup
and seven measured batches per process. For n = 17,
4,099 and 65,539, take i from 1 through n, leaving
element zero unused. Set k = 113i + 17. Use E389
and E391's sample and weight fractions. For the
exponents take (991k mod (2S+1))−S and
(701k mod (2S+1))−S, with S = 8 for local streams
and 400 for broad streams.

Measure a fresh state, a complete batch update and
one query. On the Boost side accumulate binary64
logarithms or reciprocals using the corresponding
mean or weighted mean, then exponentiate or invert.
The adapter assumes valid data in an exponent range
where its intermediate products are representable.
It has no equivalent of Kiln's validation, scaled
sums or compensation. A direct comparison with a
dedicated Boost summary remains deferred.

Use max(2,8192 div n) calls per batch. Consume each
state and sum trunc(32·log(result)+24000.375).
All checksums agreed over 5,040 measurements, including
width 16. The table shows median ± MAD in ns per stream.

| Operation | AMD w1 | AMD w4 | AMD w8 | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Geometric local 17 | 158 ± 0 | 79.97 ± 0.08 | 71.69 ± 0.02 | 55.26 ± 0.08 | 165 ± 30 | 117 ± 17 | 99.25 ± 2.35 | 51.23 ± 0.14 |
| Weighted harmonic broad 17 | 209 ± 1 | 126 ± 1 | 117 ± 0 | 14.85 ± 0.02 | 146 ± 5 | 117 ± 0 | 112 ± 0 | 15.13 ± 0.11 |
| Weighted geometric local 4099 | 45198 ± 30 | 14352 ± 5 | 13064 ± 36 | 9614 ± 10 | 36094 ± 29 | 21012 ± 14 | 20580 ± 119 | 9632 ± 518 |
| Geometric local 65539 | 492834 ± 120 | 184954 ± 571 | 138720 ± 85 | 153166 ± 216 | 292632 ± 288 | 236096 ± 5365 | 226813 ± 96 | 138084 ± 4131 |
| Harmonic local 65539 | 101704 ± 90 | 87172 ± 40 | 84903 ± 65 | 48658 ± 116 | 152336 ± 212 | 155980 ± 198 | 159151 ± 168 | 45892 ± 90 |
| Weighted geometric local 65539 | 723212 ± 381 | 229106 ± 256 | 209261 ± 316 | 154088 ± 351 | 579354 ± 854 | 335032 ± 220 | 306400 ± 582 | 147276 ± 2756 |
| Weighted harmonic local 65539 | 304240 ± 3826 | 121163 ± 476 | 116346 ± 230 | 50066 ± 506 | 329148 ± 4108 | 188632 ± 208 | 182770 ± 598 | 47836 ± 162 |
| Geometric broad 65539 | 492904 ± 310 | 184944 ± 550 | 138730 ± 120 | 152921 ± 326 | 292484 ± 196 | 231110 ± 340 | 226815 ± 56 | 130812 ± 563 |
| Harmonic broad 65539 | 256017 ± 290 | 150172 ± 445 | 147328 ± 65 | 48548 ± 5 | 216112 ± 550 | 193580 ± 60 | 196192 ± 98 | 45998 ± 188 |
| Weighted geometric broad 65539 | 814846 ± 702 | 313188 ± 611 | 245406 ± 520 | 152405 ± 250 | 661360 ± 2075 | 412304 ± 360 | 382886 ± 434 | 145452 ± 2101 |
| Weighted harmonic broad 65539 | 911592 ± 3220 | 452082 ± 320 | 410520 ± 736 | 49790 ± 566 | 681431 ± 31504 | 465016 ± 310 | 470319 ± 788 | 48256 ± 778 |

Relative to `be28893`, the bounded block path reduced
the w8 weighted harmonic median at n = 65,539 on local
data from 239.4 to 116.3 µs on AMD and from 313.0
to 182.8 µs on Intel. The corresponding unweighted
times fell from 147.5 to 84.9 µs and 191.2 to 159.2 µs.
For broad data the range checks add work before falling
back to the scaled path. Weighted harmonic medians at
the same width and size rose from 400.5 to 410.5 µs
on AMD and from 463.3 to 470.3 µs on Intel.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.73 | 412308 | 190059 | 12544 |
| AMD Boost | 0.87 | 338592 | 12556 | 11776 |
| Intel Kiln | 4.85 | 394052 | 207265 | 17428 |
| Intel Boost | 1.12 | 501208 | 12260 | 13564 |

On both CPUs a separate width-eight probe used 65,539
samples and weights, with one sample of 10⁻²⁵⁰ and one
weight of 10²⁵⁰. Its only aligned allocations were two
524,312-byte input arrays. The four summaries used
no further aligned allocations. Intel heaptrack
recorded 38 allocation calls for the entire reference
driver including setup.
