# F385–F388 · Byte regex syntax

[Contract](../byte-regex.md#f385--noncapturing-groups) · [Controls](../references.md#extended-byte-regex-syntax) · [Verification](verification.md)

## Compile and match

Noncapturing frames pass the nearest numbered parent to their
children. Word boundaries inspect absolute neighbors even when
scanning backward. Folded classes expand before negation.
A positive state limit enables counted syntax without changing
the original brace diagnostic for existing calls. Each repeated
fragment occupies an unpatched interval. Rebase branch and
successor indices in each copy while keeping group and mask
indices. Join only after copying. This preserves numbering and
charges nested counts against the same budget.

The 39,360 unnumbered grouping cases, 54,610 boundary cases,
54,610 folded searches and 49,200 counted full matches agreed
with Boost.Regex. All 60,071 counted search traces agreed on
whole matches in POSIX mode. One tied group differed. The
ordinary Boost mode agreed on that group, and all 60,071 traces
agreed after suppressing adjacent empty hits following a nonempty
hit in that mode. See the [control details](../references.md#extended-byte-regex-syntax)
for the exact difference. The native suite includes all byte
pairs, long nesting, malformed and oversized counts and original
byte offsets in replacements.

AMD at `d1aaf3a` passed 1,603 exports, 884 runners with 3,651
cases, 882 examples, ten package and export checks, 130 portability
jobs and 313 optimized builds. The later `08b3229` optimization
passed all 49 regex cases on AMD, address sanitizer checks for
counts and folding, generic and Arm checks, a package client
and 910 further sparse Boost traces. Intel passed the focused
tests, examples, builds and clients on both revisions.

## SIMD gap skipping

The initial entry filter rejected all class masks, including
the ones for literal ASCII letters. Keep the original letter in
an unused state field. Count both spellings in the three-byte
lane predicate, falling back to ordinary scanning on overflow.
A skip is legal only when no live path can consume the gap.
The scan still checks actual transitions and word boundaries.
The short-input path serves as a separate oracle on 130 offsets
for two, three and more candidate bytes.

The [paired procedure](../references.md#regex-syntax-timing-procedure)
kept 21 samples per cell. All checksums agreed. Below are median
± MAD in µs for 65,539 bytes, including result collection.

| Host and mode | Original | With folded literals | Boost |
|---|---:|---:|---:|
| AMD exact sparse | 17.82±0.14 | 17.93±0.22 | 661±1.1 |
| AMD folded sparse | 264±7.1 | 18.62±0.35 | 664±2.2 |
| AMD folded dense | 425±7.0 | 420±3.1 | 1,276±21 |
| AMD folded miss | 238±4.4 | 0.661±0.010 | 638±7.5 |
| Intel exact sparse | 16.86±1.69 | 19.52±0.78 | 564±18 |
| Intel folded sparse | 217±1.7 | 18.09±0.70 | 541±13 |
| Intel folded dense | 375±2.5 | 387±9.7 | 865±21 |
| Intel folded miss | 207±0.46 | 0.782±0.006 | 537±14 |

Only the folded sparse and all-miss workloads improved consistently.
Intel exact and dense medians rose. A 17-byte folded sparse query
took 183 and 184 ns before and after on AMD, 158 and 157 ns on
Intel. Folded construction alone took 395 and 370 ns after the
change. The tiny expressions and long runs of punctuation in this
corpus limit extrapolation.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.22 | 349256 | 82806 | 12032 |
| AMD Boost | 2.78 | 340236 | 190530 | 12032 |
| Intel Mojo | 6.30 | 356660 | 84933 | 19460 |
| Intel Boost | 6.76 | 353444 | 194138 | 13792 |

Both builds and both hosts reported 282 and 368 aligned requests
on the reduced native runs. Raw measurements are under
`profiling/F388/{amd,intel}/{trial1,trial2}`, including `paired1`.
