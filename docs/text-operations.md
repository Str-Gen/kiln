# Byte transformations and incremental search

Run `pixi run --offline --locked test-text-operations` and
`pixi run --offline --locked example-text-operations`. The
[example](../examples/text_operations.mojo) uses UTF-8 bytes.
The [library](../src/datastructures/text_operations.mojo) also accepts
arbitrary bytes, embedded zeros and empty spans.

## C09 · ASCII case conversion

`ascii_lower` and `ascii_upper` borrow the input, allocate a new List
of equal length and return it by value. The `_inplace` variants take
a mutable span and preserve size, element locations and outside guards.
No function retains a reference. Only A…Z (lowering) or a…z (raising)
change. For each of these 26 pairs a single exclusive-or with 32
changes the case. High bytes are preserved, including all multibyte
UTF-8 encodings. This operation is locale independent.

All variants run in Θ(n+1) time with constant scratch at fixed width.
There is one read and one write of each byte. By default width = 1.
For any supported power-of-two width w, process whole blocks only when
n − i ≥ w. Byte alignment suffices. Compare unsigned lanes with both
range limits and select the toggled value on matching lanes. This is
the scalar rule for each lane. The scalar tail completes [i,n).
A copy initializes every destination slot exactly once without an
intervening read or raising operation. No bytes are accessed at n = 0.

The [tests](../tests/test_text_operations.mojo) use independent alphabet
tables over all 256 bytes and pinned String.lower/upper over 0…127.
At widths 1, 4, 16 and native, vary starting offset 0…w−1 and length
0…2w+1 and 256, verify copy and mutation, and check both guards.
Include mixed UTF-8, NUL and repeated conversions. The
[Boost trace](references.md#c09--ascii-case-conversion) covers the
classic locale only.

### Case conversion measurements

Use [the CPU and build protocol](horizon.md#verification-method).
The [driver](../benchmarks/text_operations.mojo) tests 3, 17, 31,
32, 33, 63, 64, 65, 257, 4,099, 65,539 and 1,048,579 bytes, on
seeded full bytes for lowercase and cycling printable ASCII for
uppercase. Try copy and mutation separately, reserving n output bytes
for copies. Restore the input batch before timing. Validate every
byte and guard outside the timer. Measure ⌊262144/n⌋ calls clamped
to [2,4096], including copy allocation and release, and consume the
middle byte. Timed input occupies n+1 bytes per call in each of two
batch arrays. All 48 workloads agreed in their checksums. Median
ns (MAD), seven samples after two warmups.

| Operation | Host | n | Scalar | Native width | Boost |
|---|---|---:|---:|---:|---:|
| Copy lower | Intel | 3 | 33.9 (0.057) | 34.1 (0.097) | 12.4 (0.004) |
| Copy lower | AMD | 3 | 13.4 (0.01) | 13.4 (0.01) | 8.88 (0.005) |
| Lower | Intel | 33 | 10.6 (0.008) | 4.99 (0.02) | 81.1 (0.085) |
| Lower | AMD | 33 | 12.8 (0.017) | 13.9 (0.007) | 60.2 (0.069) |
| Lower | Intel | 1,048,579 | 273,830 (12,311) | 17,682 (55) | 2,280,000 (1,700) |
| Lower | AMD | 1,048,579 | 370,965 (225) | 9,324 (70) | 1,750,000 (230) |

Use native width for large contiguous buffers. It can cost more on
short tails, for example 33 bytes on the 64-lane AMD host. The Boost
adapter pays for locale-aware conversion, and short C++ strings may
fit inline. Results apply to these interfaces and distributions.

## C10 · Join byte fields

`join_bytes(fields, separator)` accepts a span of byte lists or a span
of borrowed byte spans. All input is read-only. Fields and separator
may overlap. The returned list is independent and never retains a
borrow. An empty field still occupies its place. Zero fields produce
an empty list. One field produces a copy without any separator.

For f > 0, preflight f−1 gaps. Before multiplying, compare the
separator length to ⌊Int.max/(f−1)⌋ when f > 1, then add each field
length only if it fits the remaining range. Since all terms are
nonnegative, this rejects exactly unrepresentable totals with
`TextError.size_overflow`, before allocation. Allocate exactly b
output bytes for the checked total. At each step the list holds
precisely the preceding fields and intervening gaps. Append one
separator except before the first field, then the field. Thus no
growth or temporary folded string is needed. The two overloads
share the size check and use explicit loops to preserve each
source's origin. Work is Θ(f+b+1), scratch O(1). Successful allocation
is assumed throughout, including for large representable totals.

The default suite checks 1,093 sequences of up to six fields with
three separators each by appending individual bytes. Check capacity,
a 65,539-byte separator, overlapping slices, output independence and
exact Int.max size boundaries with synthetic lengths. Compare UTF-8
fields and separators, including NUL, with pinned `String.join`.
[External cases](references.md#c10--byte-join) cover ordinary byte
lists.

### Join measurements

The [driver](../benchmarks/text_operations.mojo) varies field count
f over 1, 3, 16, 257 and 4,099, and (field, gap) lengths over (0,1),
(3,1), (128,0), (11,7) and (1,130). Keep input lists fixed. Validate
full output against a growing List before measuring. Time allocation,
concatenation, consumption of length and middle byte when present,
and release, with ⌊524288/(f+b)⌋ iterations clamped to [2,4096].
All 25 workloads agreed in checksums across three methods. Same
[builds and machines](horizon.md#verification-method), median ns (MAD)
of seven samples after two warmups.

| Lengths | f | Host | Growing List | Checked join | Boost |
|---|---:|---|---:|---:|---:|
| 3, 1 | 1 | Intel | 13.9 (0.19) | 14.5 (0.018) | 3.78 (0.004) |
| 3, 1 | 1 | AMD | 15.1 (0.052) | 16.1 (0.002) | 2.6 (0.005) |
| 3, 1 | 4,099 | Intel | 4,990 (24) | 11,100 (41) | 22,500 (10) |
| 3, 1 | 4,099 | AMD | 5,390 (10) | 11,700 (4.4) | 20,100 (170) |
| 128, 0 | 4,099 | Intel | 23,200 (130) | 15,400 (82) | 38,600 (110) |
| 128, 0 | 4,099 | AMD | 21,500 (140) | 13,800 (80) | 37,400 (75) |

Preflight pays off for the larger fields and long gaps. A growing
List with fewer length checks is faster on the tiny fields. Boost
wins on single short strings, where it can often avoid allocating.

## C11 · Chunk matching

See the [resumable KMP contract](kmp.md#c11--incremental-matching)
and the [public example](../examples/text_operations.mojo). The
default text tests split every binary input of length 0…7 in every
possible way for all binary patterns of length 0…4. Check 338,613
partitions including empty feeds against naive enumeration and the
original compiled pattern. Compare selected byte streams against
repeated pinned `String.find` with a start one byte after each hit.
Test split UTF-8, NUL, periodic and long near-matches, copied partial
state, transfer, reset and overflow rollback near Int.max. The
[Boost adapter](references.md#c11--chunk-matching) covers the nonempty
overlap semantics on a concatenated corpus.

### Stream measurements

Use [the CPU and build protocol](horizon.md#verification-method).
The driver builds alternating patterns separately. Setup plus release
of 4,099 bytes and their Int prefix table took 1,838 (2) ns on Intel
and 2,115 (25) on AMD. Also measure lengths 0, 15 and 256. In steady
state, search alternating 0,1 corpora of n = 17, 257, 4,099 and 65,539.
Compare `find_all` with reset, feeds and accumulation of all offsets.
Check both outputs against known positions, then consume hit count and
middle offset. Use ⌊65536/max(1,n)⌋ iterations clamped to [2,4096]
(minimum 4 for setup). The streaming driver retains the concatenated
hits plus one call's result. The matcher itself needs no input buffer.
All 20 paired checksums agreed. Median ns (MAD) for n = 65,539 from
seven samples after two warmups.

| Pattern | Chunk | Intel whole | Intel stream | AMD whole | AMD stream |
|---|---:|---:|---:|---:|---:|
| Alternating 15 | 1 | 36,500 (120) | 553,000 (1,100) | 45,200 (220) | 567,000 (1,700) |
| Alternating 15 | 31 | 36,500 (35) | 212,000 (290) | 44,900 (5) | 189,000 (810) |
| Alternating 255 then 2 | 4,096 | 32,600 (8) | 32,500 (12) | 42,500 (4.5) | 43,100 (5) |
| Empty | 31 | 25,300 (600) | 74,700 (320) | 23,200 (70) | 63,400 (230) |

Tiny chunks on dense hits pay for many short result lists. A page at
a time on the absent pattern approaches whole-buffer throughput.
The driver also tests the absent pattern at chunk size 31.

## C12 · ASCII prefix and suffix comparison

`ascii_starts_with_ignore_case(data, prefix)` and
`ascii_ends_with_ignore_case(data, suffix)` compare byte spans using
C09's lowercase rule. Inputs may overlap. No mutation, retained
views, allocation or locale dependence. An empty query always
matches. Reject an overlong query without inspecting bytes. For a
query of length m and input of length n ≥ m, start at 0 or n−m.
Each pair of bytes before the current position has already matched
after folding. Thus the first unequal pair decides the result, and
exhaustion means equality.

Width defaults to one. A fixed power-of-two width w compares whole
blocks at byte alignment only when m−i ≥ w. The justifying bound
for the second window is n−m+i+w ≤ n. Compare remaining pairs
individually. Both directions inspect left to right within the
selected window. On a mismatch at i inspect i+1 pairs in scalar
mode, through the end of the containing block in vector mode or
i+1 in the tail. Total time O(m+1), scratch O(1). A full match
can require inspecting every pair.

Compare all 65,536 single-byte pairs against the alphabet tables,
all slices of an ASCII probe against folded pinned String.startswith
and String.endswith, and count reads at every mismatch for lengths
0…257. Check widths 1, 4, 16 and native at every alignment and
length through 2w+1, including aliased suffixes. The
[Boost adapter](references.md#c12--ascii-edges) covers all byte
pairs and mixed high bytes.

### Edge measurements

Same [builds and machines](horizon.md#verification-method). The
driver varies m over 3, 31, 32, 33, 63, 64, 65, 257, 4,099 and 65,539.
Use matching upper and lower alphabets, or replace the leftmost or
rightmost query byte with zero on odd rows. Test both edges. Store
2m+1 bytes per pair in two batches of ⌊262144/m⌋ rows clamped to
[2,4096]. Validate every Boolean first, time only comparison and
accumulation. All 60 paired workloads agreed in their checksums.
Median ns (MAD), seven samples after two warmups.

| Query | Host | m | Scalar | Native width | Boost |
|---|---|---:|---:|---:|---:|
| Prefix | Intel | 3 | 2.59 (0.008) | 2.74 (0.008) | 15.8 (0.002) |
| Prefix | AMD | 3 | 3.91 (0.005) | 3.06 (0.005) | 13.1 (0.002) |
| Prefix | Intel | 65,539 | 29,005 (2) | 2,297 (17) | 606,480 (1,314) |
| Prefix | AMD | 65,539 | 48,413 (3.3) | 758 (3.7) | 230,384 (57) |
| Suffix, right miss | Intel | 65,539 | 32,214 (1.7) | 1,832 (7) | 403,462 (258) |
| Suffix, right miss | AMD | 65,539 | 48,420 (6.7) | 751 (3.3) | 153,468 (100) |

Native width helps on long matching runs. Even the three-byte Intel
case shows a small regression, so the block path stays optional.
Boost accepts a locale and may check a suffix in reverse order.
Its timings include those choices.
