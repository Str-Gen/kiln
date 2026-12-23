# Byte-stream CRC and record checksums

[Source](../src/datastructures/crc.mojo) · [Example](../examples/crc.mojo) ·
[Tests](../tests/test_crc.mojo) · [Benchmark](../benchmarks/crc.mojo)

`CRC32()`, `CRC32C()` and `CRC64ECMA()` create small independent streams.
A CRC detects accidental changes in a byte sequence. Applications that
require authentication need a separate mechanism.

## Configuring a stream

`CRC[CRCSpec[bits, poly, init, xor_out, reflect_in, reflect_out]]` follows
Boost.CRC's parameter order. Use the normal polynomial with its implicit
leading one omitted, even for reflected input. Use 8 to 64 bits, inclusive.
The polynomial, initial remainder and final XOR must fit in that many bits.
The last four parameters default to zero, zero, false and false. A named
type conforming to `CRCModel` can also supply all six constants. Invalid
widths and out-of-range constants fail during compilation.

| Preset | Bits | Polynomial | Initial and final XOR | Reflect input and output | Check on ASCII 123456789 |
|---|---:|---|---|---|---|
| CRC32 | 32 | 0x04C11DB7 | 0xFFFFFFFF | Both | 0xCBF43926 |
| CRC32C | 32 | 0x1EDC6F41 | 0xFFFFFFFF | Both | 0xE3069283 |
| CRC64ECMA | 64 | 0x42F0E1EBA9EA3693 | 0 | Neither | 0x6C40DF5F0B497347 |

A model computes the unaugmented checksum. It consumes exactly the supplied
bytes. No trailing zero bytes are implicit.

| Operation | Behavior | Worst-case cost |
|---|---|---|
| Construct, copy, reset | Start at the initial remainder, take an independent snapshot, or restore initial state. | O(1) |
| update_byte | Consume one byte in the current state. | O(1) |
| update | Consume an immutable span in order. Retain no borrow. Empty leaves the state unchanged. | O(n+1) for n bytes |
| remainder | Read the normal-order internal remainder, before output reflection or XOR. Empty gives the initial value. | O(1) |
| checksum | Read the optionally reflected remainder XOR the final mask. Empty applies this rule to the initial value. Neither query mutates the stream. | O(1) |
| checksums | Start afresh on each consecutive record, including a final short one. Return a new list in input order. | O(n+1) work, O(w) scratch and one UInt64 per result |

Call the static method `CRC32.checksums[width](data, record_size)` with a
positive power-of-two width. Width one is the scalar default. The input
remains unchanged. Nonpositive record sizes raise
`CRCError.invalid_record_size` even on empty input. A valid size and empty
input return an empty list. A size greater than the input length gives one
checksum for a nonempty input. The output count uses division and a
remainder test, so even Int.max as the record size requires no rounded-up
length addition.

## Why the table works

With the highest bit processed first, an incoming bit selects whether to
XOR the polynomial after shifting the register left. That decision is the
old high bit XOR the input bit. During eight such steps the lower register
bits cannot reach the feedback position before the last decision. By
linearity over bits, the contribution of the high register byte XOR the
next input byte can be precomputed. The rest of the register shifts eight
positions and the table value is XORed into it. Mask off bits outside the
model after each update.

For reflected input, store the reversed register and use the reversed
polynomial during table construction. The low byte now indexes the table
and the rest shifts right. Reverse on output exactly when input and output
reflection settings differ. Each specialization has one constant table
of 256 words, 32 bits for widths through 32 and 64 bits otherwise. A stream
itself holds one word.

The byte recurrence is serial within a record. In a full SIMD group lane
j reads byte t from record i+j. Its offset is (i+j) × record_size + t.
All lanes refer to full records and the index into the read-only table is
always one byte. Every record starts from the same initial value. Remaining
whole records and any last partial one use the stream path. See
[matched Boost.CRC checks](references.md#hash-and-bulk-data-panels) and
[performance by record size](f-series/review-wave01.md).
