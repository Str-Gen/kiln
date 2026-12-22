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
