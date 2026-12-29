# F209–F212 · Stable copies and borrowed adapters

[API and bounds](../bounded-selection.md) · [Reference cases](../references.md#boostalgorithm-stable-copies-and-output-adapters) · [Reproduction](verification.md)

## Coverage

F209 and F210 each matched 8,191 full-output Boost rows. Native tests
independently stop at the first item without space in its destination,
verify guards and resume at the reported prefix. They compare ordered
output with the pinned standard filter. Callback order is observable.
Only an explicitly pure lane predicate may classify later items in a
group before detecting a blocked match.

F211 matched 40,962 Boost sink traces. Native tests check the interleaving
of tests and writes, including a failure after an arbitrary prefix.
F212 matched 9,850 Boost range rows. Native reads use the original
unique or shared owner. The pinned compiler gives unique ownership a
distinct interior origin. An immutable origin union covers both pointer
types. Two negative probes reject an escaping reference and a write
through a shared-owner range. Both adapters exercise move-only payloads.

At `875888d`, the AMD wave passed formatting, packaging, 1,434 unique
exports, 708 test runners (3,055 tests), 706 examples, ten package and
export checks, 39 portability jobs and 267 optimized benchmark builds.
Intel passed the four focused pairs, build and packaged examples.
See local `profiling/blue0/dec29/w53/`.

## Selection costs

The [driver](../../benchmarks/bounded_selection.mojo) at `8259afb`
uses Int32 input and output starting one slot into each allocation.
For each n in 7, 65, 1024, 65539 and 1048583, seed x with 20261229
and advance x ← 1664525x + 1013904223 modulo 2³² per item. Use the
high six bits to select 1/64, 32/64 or 63/64 by comparing against
1, 32 or 63. Also test none, all and even positions. Set the low bit
of 2i on selection and test oddness. The short case uses 32/64 and a
capacity of min(13,n). Use n slots otherwise. Rotate variant order
across samples and use max(2, floor(16384/n)) calls per sample.

Check full native lists, counts and guards against the filter before
timing. Retain the output and sum consumed + 3 × matched + last written
value + 1, using −1 for the last value when empty. Use the F210 Boost
comparison for full outputs only. All 310 configurations per CPU passed
checksum checks, including explicit widths 4, 8, 16, 32 and 64.

Microseconds per full call for 1,048,583 items, median ± MAD. Width
one uses the numeric policy. The callback uses the scalar closure.

| CPU and selection | Boost | Standard filter | Callback | Width 1 | Width 8 | Width 16 |
|---|---:|---:|---:|---:|---:|---:|
| AMD none | 389 ± 0.2 | 582 ± 0.25 | 196 ± 0.46 | 311 ± 0.29 | 96.7 ± 0.42 | 38.3 ± 0.09 |
| AMD all | 272 ± 0.54 | 589 ± 1.2 | 585 ± 1.4 | 585 ± 0.76 | 125 ± 0.14 | 75.6 ± 0.67 |
| AMD alternating | 293 ± 0.48 | 585 ± 0.36 | 294 ± 0.52 | 380 ± 0.33 | 126 ± 0.34 | 70.1 ± 0.43 |
| AMD 1/64 | 503 ± 0.15 | 670 ± 0.9 | 330 ± 0.67 | 408 ± 0.18 | 196 ± 1.9 | 154 ± 0.45 |
| AMD 32/64 | 2704 ± 0.74 | 3066 ± 2.2 | 2996 ± 1.8 | 3017 ± 2.1 | 129 ± 0.33 | 70.3 ± 1.1 |
| AMD 63/64 | 329 ± 0.27 | 688 ± 1.0 | 666 ± 0.48 | 668 ± 1.1 | 126 ± 0.53 | 75.5 ± 0.27 |
| Intel none | 339 ± 1.9 | 655 ± 1.0 | 207 ± 0.2 | 312 ± 2.3 | 94.2 ± 1.6 | 82.0 ± 1.4 |
| Intel all | 617 ± 2.9 | 717 ± 1.7 | 286 ± 6.4 | 402 ± 16 | 208 ± 5.5 | 193 ± 0.64 |
| Intel alternating | 376 ± 0.95 | 668 ± 9.2 | 241 ± 2.5 | 351 ± 2.4 | 184 ± 4.1 | 169 ± 0.24 |
| Intel 1/64 | 700 ± 3.3 | 1677 ± 18 | 652 ± 3.0 | 864 ± 3.1 | 697 ± 26 | 720 ± 16 |
| Intel 32/64 | 6576 ± 4.1 | 6728 ± 110 | 5789 ± 10 | 5856 ± 6.7 | 6236 ± 6.4 | 5869 ± 5.8 |
| Intel 63/64 | 658 ± 1.9 | 1810 ± 0.72 | 889 ± 1.1 | 1032 ± 1.7 | 746 ± 1.8 | 961 ± 2.0 |

On the 32/64 case, width 16 processed 14.9 billion input items per
second on AMD and 179 million on Intel. The callback processed 350
million and 181 million respectively. At n = 7 the callback took
2.93 ± 0.01 ns on AMD and 2.88 ± 0.03 ns on Intel. Width 16 took
3.55 ± 0.02 and 3.57 ± 0.01 ns. With 13 output slots and the longest
input, the callback took 20 ± 0.5 and 31 ± 2 ns. The short case uses
very few calls per sample and is sensitive to timer overhead.

The AMD executable uses AVX-512 `vpcompressd`. The Intel host has
AVX2 and lacks that operation. Input predictability and size change the
ranking. Keep the scalar default. Choose a wider policy only after
measuring the intended distribution. The scalar callback and lane
paths allocate no output buffers. Separate runs on both CPUs each counted
385 aligned allocations, corresponding to the 35 fixtures with input,
reference, eight validation buffers and one timed output per fixture.

| Machine and driver | Build s | Build peak KiB | Text bytes | Run peak KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.73 | 325716 | 65673 | 23808 |
| AMD Boost | 0.45 | 164180 | 5851 | 12032 |
| Intel Mojo | 5.14 | 342232 | 70762 | 35744 |
| Intel Boost | 0.57 | 187436 | 5278 | 13704 |

The Mojo driver includes eight paths with validation. The Boost binary
measures one scalar path with full capacity. Local results are under
`profiling/F210/amd/trial2/` and `profiling/F210/intel/trial1/`.
