# F341–F344 · Windows path text

[Contract](../windows-path.md) · [Boost.Filesystem controls](../references.md#windows-lexical-paths) · [Verification](verification.md)

## A lexical cross-platform subset

The owner caches root offsets and can lend path components without
allocating an array. Joining distinguishes drive-relative paths,
directory-relative paths and absolute replacements. Normalization
uses the output buffer as a stack and protects the root. Cancellation
can leave a trailing separator after a surviving parent, so another
pass can change that spelling.

The Boost v4 comparison selected the Windows path implementation
on Linux and ran the lexical routines over ASCII with wide native
strings. It did not use Windows file APIs. All 7,803 decompositions,
7,803 component sequences, 9,180 joins and 16,875 normalization
results agreed. For the iterator, compare the directory using its
original separator. Native tests add UTF-8 input, invalidation of
borrowed storage, 12,000 cancellations and independent stack and
stdlib checks.

AMD at `ee27c87` passed 1,578 export checks, 840 test runners with
3,508 cases, 838 examples, ten package and export checks, 105
portability jobs and 302 optimized drivers. Intel passed the focused
suites, examples, package builds and package clients. See
`profiling/blue0/dec29/w86`.

## Short names and long names

The [procedure](../references.md#windows-path-timing-procedure)
gave matching checksums on 80 variants over 16 workload and size
pairs. Values are median ± MAD in µs over 21 samples at 4,099
units. Cells show widths 1, 16, 32, 64 then Boost.

| Workload | AMD | Intel |
|---|---|---|
| Iterate dense | 47.2±0.025 / 42.7±0.025 / 41.3±0.096 / 41.7±0.030 / 135±0.38 | 42.5±0.23 / 36.4±0.094 / 39.2±0.11 / 38.6±0.036 / 155±0.42 |
| Iterate sparse | 134±0.09 / 39.8±0.06 / 28.4±0.035 / 26.6±0.13 / 691±1.4 | 154±0.31 / 41±0.14 / 36.1±0.15 / 35.1±0.085 / 525±0.37 |
| Normalize dense | 94±0.6 / 85.5±0.5 / 84.3±0.12 / 83.6±0.28 / 37.9±1.3 | 83.7±0.95 / 74±0.49 / 79.5±0.68 / 75.9±0.24 / 53.3±0.63 |
| Normalize sparse | 150±1.3 / 65.4±0.21 / 49.4±0.47 / 43±0.18 / 704±20 | 174±0.65 / 45.1±0.71 / 46.3±0.7 / 44.5±1.4 / 983±14 |

Long components benefited most from SIMD. Boost normalized the dense
cancellation pattern faster on both hosts. Its iterator materializes
wide path elements. Mojo iterates borrowed UTF-8 spans. The two
representations read different byte counts per path.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.00 | 330952 | 88121 | 13056 |
| AMD Boost | 1.17 | 231084 | 17666 | 12252 |
| Intel Mojo | 5.91 | 355368 | 88120 | 19388 |
| Intel Boost | 4.22 | 291612 | 28406 | 13788 |

Both hosts recorded 52 and 68 aligned allocations in reduced native
runs at one and two repetitions. The difference equals one per added
normalization across the 16 width, size and pattern combinations.
Raw data is under `profiling/F344/{amd,intel}/trial1`.
