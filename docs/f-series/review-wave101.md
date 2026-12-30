# F401–F404 · Two-way relation edits

[Contract](../bimap.md#f401--extract-a-stored-relation) · [Controls](../references.md#bimap-edits) · [Verification](verification.md)

Extraction keeps the removed row outside the dense table and
repairs the last row's incoming link on each side before any
shrink. Replacement checks both indices before committing. An
exchange rekeys two right links and uses a temporary pop to swap
distinct right fields safely. Merge walks backward, checking both
conflicts and growth before detaching a source row. Only a
previously checked survivor can move into the resulting hole.

The two Boost.Bimap unordered views agreed for 4,420 extractions,
23,409 replacements, 12,529 swaps and 16,896 merges. Only
replacement has a matching whole-row edit in the map view.
The other controls compose reads, insertions and erasures.
Native tests compare both directions with independent Dicts,
preserve original representatives through equivalent probes,
force collisions and check move-only lifetimes through slot reuse.

AMD at `711624f` passed 1,613 exports, 900 test leaves with
3,703 cases, 898 examples, ten package and export checks, 134
portability jobs and 317 optimized drivers. Intel passed the
focused tests, examples, builds and clients.

## Measured edits

With the [identity-hash procedure](../references.md#bimap-edit-timing-procedure)
all 60 cells per CPU agreed on checksums. Medians ± MAD below
are Kiln / Boost in µs for 65,539 pairs and ns for seven.
The timed batches exclude setup and the final two-way audit.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 65539 | 1.08e+03±1.1 / 387±0.71 | 1.7e+03±13 / 1.21e+03±16 |
| 1 65539 | 618±1.4 / 372±1.8 | 830±16 / 898±9.6 |
| 2 65539 | 697±1.2 / 1.48e+03±9.7 | 1.62e+03±2.1e+02 / 3.82e+03±1.1e+02 |
| 3 65539 | 1.2e+03±1.4 / 1.33e+03±4 | 4.53e+03±72 / 3.52e+03±54 |
| 4 65539 | 774±4.3 / 925±1.9 | 2.42e+03±56 / 2.43e+03±38 |
| 5 65539 | 131±2 / 229±1.1 | 295±10 / 569±6.7 |
| 2 7 | 89.8±1.6 / 168±0.73 | 85±7.4 / 335±12 |

Boost extracted faster and the swap composition required more
work than exchanging partners directly. Replacement and disjoint
merge favored different engines by host. Half-conflicted merge
was close on Intel. Fully conflicted merge avoided removals and
growth. Variability was high on Intel for swaps. This comparison
does not isolate a single hash probe or allocator. Both allocation
checks counted 420 and 840 aligned calls respectively, including
preparation, rebuilds and cleanup.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.50 | 314136 | 66389 | 32256 |
| AMD Boost | 1.24 | 336208 | 69319 | 15248 |
| Intel Mojo | 4.71 | 323904 | 67924 | 38780 |
| Intel Boost | 3.00 | 413256 | 115725 | 15564 |
