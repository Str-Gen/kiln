# F325–F328 · Unique owners in hash tables

[Contract](../pointer-hash.md) · [Boost.Pointer Container controls](../references.md#unordered-pointer-owners) · [Verification](verification.md)

## Ownership checks

The same open-addressed table now accepts movable values and guards
the operations that copy them. A pointer map can own even an immovable
payload. Rehash moves entries and preserves addresses. A transfer finds
both slots before taking from the source. Extraction leaves a tombstone
and returns the stored representative, including when a distinct but
equivalent key was used for lookup.

The pinned Dict and lifetime counters cover address identity, lookup,
replacement and release. Boost matched 645 ownership records, 8,192
insertion and exchange outcomes, 8,192 extraction steps and 28,672
transfer or merge states. The Boost duplicate control checks presence
before handing over ownership. Direct Boost insertion would destroy
a rejected incoming object. Mojo also checks unlike probe policies,
empty pending owners, forced collisions and move-only constraints.

AMD at `d5d0942` passed 1,556 export checks, 824 test runners with
3,451 cases, 822 examples, ten package and export jobs, 102 portability
jobs and 298 optimized drivers. Intel passed the focused suites,
examples, package builds and package clients. See
`profiling/blue0/dec29/w82` and `profiling/F328/{amd,intel}/trial1`.

## Growth, queries and destructive operations

The [procedure](../references.md#unordered-pointer-timing-procedure)
separates allocation and growth, a hit and miss per key, merging
and ordered extraction. All 128 variants agreed on checksums for
32 workload and size pairs across both hosts. Each cell gives
median ± MAD in ms for 65,539 source entries over 21 samples,
in order of native widths 1, 16, 64 and Boost. The grouped hash
gives eight consecutive keys the same hash.

| Workload | AMD | Intel |
|---|---|---|
| Build | 1.94±0.048 / 2.38±0.009 / 2.36±0.0041 / 3.01±0.017 | 6.07±0.14 / 6.56±0.084 / 7±0.14 / 5.28±0.067 |
| Query | 0.368±0.027 / 0.757±0.0023 / 0.833±0.01 / 0.58±0.0022 | 0.996±0.068 / 1.68±0.048 / 1.92±0.082 / 1.35±0.017 |
| Merge | 1.6±0.016 / 1.09±0.0042 / 1.11±0.0026 / 2.18±0.0036 | 3.2±0.096 / 3.69±0.062 / 3.91±0.12 / 4.77±0.22 |
| Extract | 0.915±0.015 / 1.24±0.0094 / 1.33±0.016 / 1.22±0.002 | 2.56±0.27 / 3.89±0.18 / 4.14±0.12 / 4.09±0.087 |
| Grouped build | 2.23±0.0055 / 2.67±0.013 / 2.73±0.0055 / 1.95±0.015 | 6.44±0.11 / 7.37±0.072 / 7.63±0.099 / 4.04±0.06 |
| Grouped query | 0.689±0.0029 / 1.26±0.028 / 1.27±0.021 / 0.828±0.0051 | 2.38±0.032 / 2.45±0.062 / 2.67±0.09 / 1.84±0.064 |
| Grouped merge | 1.8±0.0035 / 1.5±0.0031 / 1.55±0.017 / 1.3±0.0032 | 4.21±0.13 / 5.02±0.11 / 5.28±0.14 / 2.62±0.18 |
| Grouped extract | 0.874±0.0074 / 1.2±0.0071 / 1.23±0.009 / 0.946±0.0051 | 2.09±0.055 / 2.73±0.039 / 2.95±0.07 / 2.88±0.048 |

Scalar probes gave the lowest native medians on both hosts for
construction, queries and extraction here. On AMD width 16 improved
the merge, while Intel favored scalar probes for that stage as well.
Boost took less time on grouped merges on both hosts. Keep scalar as
the default. These results depend on growth, probe distribution and
allocator behavior.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.25 | 343884 | 103808 | 44796 |
| AMD Boost | 1.14 | 289672 | 36954 | 12032 |
| Intel Mojo | 5.74 | 354252 | 104520 | 50140 |
| Intel Boost | 2.47 | 374092 | 36189 | 13788 |

The two smaller sizes took 742 and 1,484 aligned allocation calls
with one and two repetitions on both hosts. These counts include
payload creation and backing store growth. Runtime RSS is a
process peak including launcher overhead and can obscure small
differences in heap usage.
