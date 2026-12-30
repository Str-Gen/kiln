# E333–E336 · Growing histograms

[Contracts and invariants](../growing-histograms.md) · [Boost.Histogram panels](../references.md#boosthistogram-growing-axes) · [Native driver](../../benchmarks/growing_histogram.mojo)

## Evidence

At `49509cc` the locked AMD wave passed formatting,
packaging, 3,573 reported cases, three standalone
runners, 802 examples and eight new package clients.
Intel passed the focused suites and examples across
the changes, the final integer, regular and batch
suites from source, and all 19 new cases and four
examples as package clients. All eight clients passed
generic x86-64 and AddressSanitizer on AMD and compiled
to AArch64 Linux objects. Arm execution remains open.

The four external traces agreed on 524,358 integer,
524,358 regular, 409,665 category and 2,949,185
batch fields. The regular trace uses bin interiors.
On a separate exact-edge panel, Boost selected the
previous bin at 4,560 internal edges and included
the top endpoint in 512 nonmutating lookups. Kiln
returned the half-open model's indices at all
131,840 points. Native tests also exercise copied
axes, noncommutative accumulators, unaligned spans,
upper and lower growth, limit checks and rollback.

## Reproduction

Use the [wave 59 hosts and builds](review-wave59.md#reproduction).
Restart the driver's 64-bit recurrence at 20261230 per
length. Use n = 257, 4,099 and 65,539. Walk outwards
from zero through ±128 then use the high word modulo
257 minus 128. For the hot series keep only every
32nd key, filling the other positions with zero. Map
k to (k+0.5)/4 for the regular axis. Begin with one
bin containing zero or one label equal to zero.

Configure the three linked Boost growth axes with
vector storage of unsigned 64-bit counts. Separate
construction, individual updates on a previously
filled histogram, and batches on both initial and
previously filled seeds. For each batch copy the seed,
apply a transaction, and consume the resulting length
plus the middle cell. For the Boost transaction, copy
the target, apply scalar updates and move back on
success. Point runs retain counts and consume bin
zero. Kiln additionally checks a 257-bin limit and
counter overflow. Compare valid streams only.

Use CPU 3, three process pairs, reversing program order
in the second pair. Discard two warmup batches and time
seven per process. Each batch repeats 1+⌊8192/n⌋ times,
or 1,024 times for construction. All 5,628 timed
checksums agreed across matching configurations.

## Measurements

Median nanoseconds per call ± median absolute deviation.
The first table uses n = 65,539. Width one applies
scalar updates in order. Wider numeric batches admit
a range and classify groups of coordinates.

| Workload | AMD 1 | AMD 4 | AMD 8 | AMD 16 | AMD Boost | Intel 1 | Intel 4 | Intel 8 | Intel 16 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Integer growth | 387445 ± 8172 | 33330 ± 110 | 31588 ± 200 | 39379 ± 50 | 123627 ± 361 | 437005 ± 3300 | 217796 ± 399 | 213324 ± 282 | 225391 ± 126 | 31467 ± 297 |
| Regular growth | 534367 ± 1983 | 55293 ± 269 | 46851 ± 281 | 50977 ± 190 | 176076 ± 841 | 589757 ± 7223 | 247153 ± 1209 | 236442 ± 127 | 238643 ± 270 | 84013 ± 5011 |
| Hot growth | 215716 ± 131 | 21823 ± 291 | 26811 ± 90 | 48653 ± 40 | 114983 ± 3224 | 225700 ± 938 | 63821 ± 27 | 73626 ± 125 | 128445 ± 615 | 82493 ± 699 |
| Integer steady | 377180 ± 531 | 33631 ± 110 | 31858 ± 360 | 39590 ± 70 | 117518 ± 1282 | 433586 ± 2847 | 217684 ± 709 | 213483 ± 359 | 225576 ± 260 | 23770 ± 240 |
| Regular steady | 526736 ± 1021 | 55484 ± 171 | 47061 ± 290 | 51047 ± 130 | 169235 ± 510 | 582854 ± 7504 | 247369 ± 212 | 236626 ± 145 | 239106 ± 660 | 76378 ± 4689 |
| Hot steady | 215465 ± 70 | 21833 ± 251 | 26961 ± 61 | 48874 ± 200 | 129655 ± 1804 | 226122 ± 1774 | 63956 ± 36 | 73847 ± 100 | 128355 ± 484 | 81681 ± 109 |

| Workload | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Integer setup | 13.34 ± 0.03 | 26.60 ± 0.09 | 15.86 ± 0.34 | 10.50 ± 0.02 |
| Regular setup | 13.41 ± 0.03 | 12.17 ± 0.01 | 13.12 ± 0.05 | 10.57 ± 0.02 |
| Category setup | 69.63 ± 0.58 | 16.54 ± 0.20 | 69.01 ± 2.97 | 12.88 ± 0.01 |
| Integer growth 257, w8 | 182 ± 4 | 6227 ± 119 | 1040 ± 118 | 5871 ± 55 |
| Regular growth 257, w8 | 264 ± 1 | 7220 ± 33 | 935 ± 8 | 6323 ± 45 |
| Integer points 65539 | 380074 ± 3315 | 26710 ± 100 | 443755 ± 10014 | 27828 ± 151 |
| Regular points 65539 | 546235 ± 3365 | 70336 ± 470 | 621317 ± 4966 | 75146 ± 1515 |
| Category points 65539 | 715580 ± 2274 | 1632114 ± 1732 | 871027 ± 2599 | 1243984 ± 1946 |
| Category growth 65539 | 575539 ± 481 | 1711273 ± 3686 | 616239 ± 4273 | 1325664 ± 7022 |
| Category steady 65539 | 570241 ± 721 | 1700797 ± 1773 | 609713 ± 6949 | 1312218 ± 6845 |

Staging one contiguous trial and merging equal unit
groups reduced integer growth at width eight from
286,482 to 31,588 ns on AMD and from 439,837 to
213,324 ns on Intel. Regular growth went from 333,343
to 46,851 ns and from 515,170 to 236,442 ns. The
width-four hot case went from 95,624 to 21,823 ns
and from 261,632 to 63,821 ns. The previous build
was `fb40343`. Boost remained faster for both uniform
numeric streams on Intel. Hot runs favor width four
here. Category timing depends on label cardinality
and hash quality.

## Space and build costs

Both hosts' aligned-allocation traces on the 257-key
prefix showed one 2,056-byte allocation inside each
numeric width-eight growth or steady transaction.
Previously growth took three calls totaling 2,064
bytes and the steady case took two totaling 2,056
bytes. Already admitted scalar fills took none.
Category growth needed 58 calls totaling 56,352 bytes
including dictionary expansion. These probes exclude
the caller's seed copy. Intel heaptrack reported
302,273 allocations for the entire C++ driver including
setup and all repetitions. The counts from these
different scopes are separate observations.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.08 | 405220 | 133834 | 12800 |
| AMD Boost | 0.97 | 223592 | 57696 | 12032 |
| Intel Kiln | 3.92 | 424004 | 136707 | 19476 |
| Intel Boost | 1.90 | 257256 | 54325 | 13564 |
