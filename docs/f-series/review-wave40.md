# F157–F160 · Typed binary archives

[API](../archive.md) · [Comparison](../references.md#boostserialization-typed-archives) · [Driver](../../benchmarks/archive.mojo)

## Transactions and lengths

The writer owns a [RecordWriter](../records.md). Save its length
before each operation. On error shrink back to that mark, retaining
earlier bytes. Record lengths are backfilled after a successful
body. Only offsets survive a buffer growth. A scalar reserves
exactly its field width and writes every byte before any further
operation. A general sequence checks its minimum space, then
reserves at least that much with geometric growth.

Readers share byte storage. A trial cursor and item budget commit
together. For count k and minimum item size m require k ≤ budget
and k ≤ remaining/m. Check the decoded storage size separately.
A nested reader is bounded by the declared length and must finish
at its end. These checks cover nested lists, framed collections
and custom move-only payloads. The bulk policy reuses the same
header and budget checks before calling the integer batch kernels.

## Checks

All 8,192 records agreed on decoded values with Boost.Serialization.
The independent renderer agreed on all 1,063,360 Kiln bytes.
Boost uses different metadata, object tracking and stream framing.
No binary interchange with Boost is implied.

Native tests include exact unaligned fields, all bits of floating
samples, every truncated prefix of a nested move-only collection,
254 invalid presence tags, incorrect versions and tags, total
item limits, record boundaries and rollback after user errors.
The general and bulk policies agree at five widths including
empty and odd sizes. All four runners passed address and leak
checks. Negative builds reject an out-of-range version, invalid
type tag, half precision, width three and a stale writer borrow.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 7, 65,
257, 1,027 and 4,099 elements. Restart the reference sequence per
length. Take its high 31 bits as a signed 32-bit value. Use tag 42
and version 7 on each list. Time a complete round trip and a decode
from a prepared buffer. Separately round-trip optional values,
omitting every third starting with index zero. Compare same-library
round trips through each native format. Consume the length and
one value after every operation. All 3,045 checksums matched.

Median ± median absolute deviation in ns at 4,099 entries follows.
The initial general encoder grew the buffer a field at a time
and zeroed each new field before replacing it.

| Operation | Initial general | Final general | Bulk, 16 lanes | Boost |
|---|---:|---:|---:|---:|
| Round trip | 17,890 ± 60 | 11,774 ± 20 | 457 ± 3 | 1,996 ± 17 |
| Decode | 5,021 ± 13 | 5,001 ± 6 | 137 ± 3 | 781 ± 13 |
| Optional round trip | 21,199 ± 264 | 18,839 ± 63 | — | 113,758 ± 858 |

The general integer path costs more than Boost here. The contiguous
bulk round trip took 4,156, 1,128, 674 and 534 ns at widths 1, 2,
4 and 8. At seven entries width 16 took 105 ns and the general
encoder took 122 ns including decoding.

## Integration

Eight focused tasks took 4.5 seconds on four workers. Eight package
clients took 4.1 seconds on five. Formatting left 1,502 files
unchanged. The package measured 5,468,378 bytes. The lock stayed
unchanged. All 910 tasks passed in 338.7 seconds on seven workers.
The 456 runners covered 2,101 reported cases and three standalone
checks, alongside 454 examples. Generic x86-64 passed the 15
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 704 relative links.
