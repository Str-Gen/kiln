# F073–F076 · Editing URL components

[API and semantics](../url-editing.md) · [Reference procedure](../references.md#url-editing-panels) · [Driver](../../benchmarks/uri_edits.mojo)

## Checks

The existing byte codec and borrowed URI parser supply validation and
escaping. The standard library provides string splitting, ASCII case
conversion and hex formatting. Native checks exercise all byte values,
escaped delimiters, encoded and decoded edits, invalid replacements,
copies, empty markers, relative first-segment colons, protected path
prefixes and the distinction between absent and empty values. They
also check 2,401 combinations of dot, empty, escaped and ordinary
segments, including normalization idempotence. The path stack follows
the linear push and pop argument in CLRS, fourth edition, chapter 10.

Full-group validation uses a mask for the legal ASCII ranges and pairs
of shifted hex masks for percent escapes. Only delimiters strictly
before the first exceptional byte count. The scalar continuation then
validates that byte with the original absolute offset. The independent
scalar alphabet uses the existing character predicates. Native checks
compare counts and errors for every byte in three positions relative
to an escape at 16 offsets across the widths. The path and query
editors own pieces copied from validated slices. Splitting never
interprets an encoded slash or ampersand as a separator.

All 30,330 matched output strings agreed with Boost.URL.

| Operation | Inputs |
|---|---:|
| Normalization | 16,898 |
| Default reference resolution | 12,645 |
| Path edits | 525 |
| Query edits | 262 |

Normalization and resolution used all seven widths. The generated
editor workloads compared all seven as well. Boost counts one blank
flag for a bare `?`. Kiln's existing `QueryPairs` counts zero in the
empty byte sequence. That explains one initial difference. Starting
with no query marker in Boost pairs the zero-field states. The strict
resolution option has separate native checks, including `s:sub` with
an `s` base, encoded dots and parents above the root.

## AMD timing

Use Mojo 1.3.0 (`421b1046`), default optimized build, and g++ 13.3
C++20 `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Pin one
logical CPU of the Threadripper PRO 9955WX. Each process runs two
warmups and seven measurements of `max(2,16384//n)` calls at n=7, 67
and 509. Callers parse the inputs, run all edits and own the final
string. Consume the length and middle byte. All 2,709 sampled
checksums agreed across three processes, including the initial scalar
and grouped implementations. Median ± median absolute deviation in ns
per complete call at n=509 follow.

| Operation | Initial scalar | Final scalar | Width 16 | Width 64 | Boost |
|---|---:|---:|---:|---:|---:|
| Normalize plain | 37,323 ± 378 | 26,655 ± 150 | 16,877 ± 44 | 19,703 ± 17 | 22,026 ± 777 |
| Normalize escaped | 41,987 ± 657 | 28,440 ± 248 | 23,508 ± 81 | 19,542 ± 88 | 48,689 ± 297 |
| Query edits | 17,475 ± 19 | 11,274 ± 58 | 9,394 ± 15 | 7,689 ± 8 | 6,146 ± 27 |
| Path edits | 9,667 ± 36 | 9,868 ± 29 | 8,763 ± 18 | 7,511 ± 19 | 12,458 ± 55 |
| Resolve sibling | 9,775 ± 22 | 6,321 ± 96 | 6,318 ± 32 | 5,182 ± 26 | 16,172 ± 178 |

Moving the scalar alphabet to a compile-time table helped query and
reference validation. Bulk copying after a separator scan reduced
field construction time. A trial fusing the separator and field writes
regressed both editors. Scalar path editing still costs roughly 2%
more than its first version. Boost leads on these query edits and the
best normalization width differs by input. Width one stays the default.

## Verification

Staged source `fe1420cc3e9b4ebd15fb29064d98ea4074b0057f` used the
unchanged lock. Formatting left 1,277 files unchanged. The package
measured 4,847,793 bytes and the benchmark text 220,428 bytes. The
ten focused programs ran in 4.2 seconds from source and 6.5 seconds
against the package. The full AMD check passed 372 test runners,
370 examples, 1,841 cases in 369 summaries and three additional
assertion programs. Separate probes rejected widths 0, 3 and 128.
The path probe reached the lower-level lane-mask constraint. Generic
x86-64 ran the 25 focused cases. All ten programs and the driver
compiled for generic Linux AArch64. Intel and ARM execution are pending.
