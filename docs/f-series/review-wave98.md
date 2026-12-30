# F389–F392 · JSON Merge Patch

[Contract](../json-merge.md) · [Controls](../references.md#json-merge-patch) · [Verification](verification.md)

## Merge and synthesis

An object patch schedules unchanged, changed and new members
in their final order. Only null members delete keys. The explicit
stack and preorder builder avoid recursion and repeated root
copies for individual changes. A sequence validates all inputs
before skipping edits made obsolete by a later root replacement.

Patch generation pairs corresponding object members, marks
required edits from leaves to root and writes only the selected
members. Scalar and array comparisons share the exact equality
kernel. Any added null member below an object would delete its
name. Report that target position. Arrays are opaque replacements
and may contain nulls freely.

Native tests include all 15 examples from RFC 7396 Appendix A,
4,096 flat inputs for each of merging and generation, all prefixes
of a UTF-8 patch, 4,096 ordered sequences and depth 12,000. The
composed Boost.JSON controls agreed on 10,000 single applications,
12,800 text inputs, 10,000 sequences and 10,000 patch generation
decisions. Both implementations reapplied the 5,700 representable
patches and rejected 4,300. Boost has no identified direct API
for these operations at the selected revision.

A generic throwing document constructor inside a typed error
assertion changed how the pin handled the nested error. The
suite constructs the second operand before asserting the merge
error. See `profiling/blue0/dec29/389-probe-errors.log`.

AMD at `b8d67fc` passed 1,607 exports, 888 runners with 3,668
tests, 886 examples, ten package and export checks, 130 portability
jobs and 314 optimized drivers. This full pass also includes the
wave 97 SIMD follow-up. Intel passed the focused tests, examples,
builds and package clients.

## Measured workloads

The [procedure](../references.md#merge-patch-timing-procedure)
keeps the original source intact. All 80 variants agreed on
checksums. Median ± MAD below in µs for 4,099 indexed members,
21 samples per cell.

| Mode and size | AMD Mojo / Boost | Intel Mojo / Boost |
|---|---:|---:|
| 0 4099 | 339±6.2 / 193±3.5 | 407±6.2 / 183±21 |
| 1 4099 | 408±3.3 / 230±2.6 | 510±5.3 / 188±2.3 |
| 2 4099 | 969±9.9 / 215±2.3 | 1.18e+03±9.1 / 176±6 |
| 3 4099 | 309±1.9 / 166±3.2 | 315±3.8 / 188±2.4 |
| 4 4099 | 42.7±0.46 / 229±1.6 | 45.1±0.33 / 198±4.1 |

Boost's mutable copy was faster on the prepared and text patches
(0 and 1), the three-step object plan (2) and generation (3).
The native sequence rebuilds intermediate snapshots. On the
replacement plan (4) it can skip the initial object change after
validation. That case favored Kiln at the larger sizes. The Intel
prepared patch comparison had higher relative variability.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.95 | 374616 | 149614 | 23296 |
| AMD Boost | 5.38 | 464204 | 436184 | 12032 |
| Intel Mojo | 7.72 | 391888 | 150337 | 30148 |
| Intel Boost | 13.11 | 521444 | 459528 | 13820 |

The reduced native runs used 1,030 and 1,532 aligned allocations
on both hosts. Raw data is in `profiling/F392/{amd,intel}/trial1`.
