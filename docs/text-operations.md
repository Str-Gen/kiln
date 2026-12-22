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
