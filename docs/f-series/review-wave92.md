# F365–F368 · Dynamic bitset growth and intersection

[Contract](../dynamic-bitset.md#f365--grow-by-one-bit) · [Boost.DynamicBitset controls](../references.md#dynamic-bitset-growth-and-intersection) · [Verification](verification.md)

## Partial words

The bitset maintains zero padding. A pop clears the removed bit
or drops its word. Appending a run of whole words needs exactly
one new word per input even at a partial offset. At an unaligned
seam, adjacent input words supply disjoint fields. Both vector
loads fit because the last carry has its own scalar store.
Zero padding also lets an intersection query stop at the shorter
storage length even when the last word has different logical sizes.

A Boolean list models growth, removal and padding. Native checks
compare fixed membership and intersection against the pinned
BitSet. They exercise every offset, the two numeric bit orders,
all seven widths, stale-bit rejection after a pop and source
subspans starting beyond a guard word. Compile probes reject
width three. Boost agreed on 33,540 pushes, 50,310 removals,
34,320 packed appends and 66,564 five-decision intersection traces.

AMD at `896a477` passed 1,595 exports, 864 runners with 3,583 cases,
862 examples, ten package and export checks, 122 portability jobs
and 308 optimized drivers. See `profiling/blue0/dec29/w92`. Intel
passed focused tests, examples, builds and package clients. The
first Intel helper assumed a filename for the pre-existing bitset
example. The retry resolved the committed Pixi task to
`dense_membership.mojo` and passed at the same revision.

## Scheduling two groups

Intel's width-eight shifted loop emitted four unaligned 256-bit
loads and two stores per group. It ran slower than scalar for
65,539 words, including on a second series of ten process pairs.
At `ec6e3ec` targets with four UInt64 lanes group two complete
eight-word steps before the remaining group and scalar tail.
The first short paired trial had large changes in control timings
between Intel processes. We repeated it with ten process trios,
discarded the first and kept 63 samples. All 260 variants agreed
on checksums for their mode and size.

The revised Intel median with thirteen header bits fell from
65.3±0.26 to 20.0±0.11 µs for low-first order and from 70.5±0.42
to 43.9±0.13 µs for high-first order at width eight. On AMD,
where the compile-time condition is false, the corresponding
low-first medians were 6.68 and 6.59 µs. Native and forced
Haswell targets reported eight and four lanes on AMD. Both
passed AddressSanitizer, including all lengths 1 through 80
at eight word offsets. The revised version passed both CPUs'
focused checks and the repeated Boost append trace.

## Throughput and overhead

For 65,539 words the [long paired run](../references.md#bit-growth-timing-procedure)
gave the following median ± MAD in µs. Columns show the revised
native scalar, widths four and eight, then the matching Boost
control. High-first Boost includes the reversal adapter.

| Host and operation | Scalar | Four | Eight | Boost |
|---|---:|---:|---:|---:|
| AMD aligned | 12.4±0.054 | 6.20±0.085 | 5.63±0.14 | 17.6±0.11 |
| AMD shifted | 17.1±0.045 | 7.73±0.074 | 6.59±0.12 | 43.8±0.03 |
| AMD shifted high-first | 25.2±0.045 | 9.29±0.12 | 8.18±0.095 | 262±0.62 |
| AMD last bit | 12.7±0.058 | 5.93±0.19 | 5.78±0.21 | 24.3±0.027 |
| AMD miss | 12.6±0.052 | 5.93±0.19 | 5.81±0.18 | 24.3±0.02 |
| Intel aligned | 25.5±0.25 | 19.2±0.60 | 17.3±0.55 | 36.1±3.2 |
| Intel shifted | 37.3±0.57 | 22.0±0.21 | 20.0±0.11 | 77.5±1.5 |
| Intel shifted high-first | 67.4±0.10 | 29.1±0.30 | 43.9±0.13 | 923±8.7 |
| Intel last bit | 51.7±0.15 | 16.5±0.043 | 15.8±0.019 | 16.1±0.097 |
| Intel miss | 51.7±0.12 | 16.5±0.028 | 15.8±0.018 | 16.0±0.024 |

These gains depend on size and operation. At 17 words Boost
shifted append took 24.5 ns on AMD and 31.6 ns on Intel, versus
35.4 and 73.5 ns at native width eight. For an immediate match
at the large size, native scalar and width eight took 0.759 and
1.11 ns on AMD, 3.38 and 3.33 ns on Intel. The scalar default
avoids extra specialization. For individual pushes of the large
input, native and Boost medians were 13.2 and 2.41 ms on AMD,
31.5 and 10.1 ms on Intel. Draining took 5.73 and 3.66 ms on
AMD and 13.4 and 11.5 ms on Intel.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD original | 2.99 | 326264 | 96234 | 14336 |
| AMD revised | 3.00 | 326972 | 96234 | 14336 |
| AMD Boost | 0.72 | 227520 | 12623 | 12032 |
| Intel original | 5.85 | 335252 | 99574 | 21752 |
| Intel revised | 5.73 | 338836 | 100230 | 21576 |
| Intel Boost | 1.08 | 252756 | 12094 | 13784 |

On both hosts and revisions the reduced run recorded 178 and
266 native aligned allocations for one and two repetitions. Raw
results are under `profiling/F368/{amd,intel}/trial{1,2}` with the
original `recheck`, short `paired1` and longer `paired2` series.
