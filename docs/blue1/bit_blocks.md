# D16 · Portable UInt64 bit blocks

[Example](../../examples/bit_blocks.mojo) · [Native contracts](../../tests/test_bit_blocks.mojo)

`DynamicBitSet.from_blocks(n, blocks, order)` and
`bits.assign_blocks(n, blocks, order)` borrow a List of numeric UInt64
words. The first returns an independent bitset and the second replaces
the receiver. `bits.to_blocks(order)` returns a new independent List.
Pass the order explicitly on each call. Block j always covers logical
indices 64j through min(n,64j+64) exclusive. For offset i within this
block, `BitOrder.lsb_first` reads bit i and `BitOrder.msb_first`
reads bit 63−i, with bit zero worth 1. This convention is independent
of native byte order. Byte serialization needs a separate byte-order
agreement.

Check n nonnegative and exactly ceil(n/64) words, including no words
for n=0. Require zero padding in the final partial word, on the high
side for least-significant-first or low side for most-significant-first.
Reject malformed blocks before changing the receiver. No bitset
storage is exposed. Prior exports and source blocks remain independent.
Allocation failure follows List.

## Proof and review

Use direct addressing as in CLRS 4th ed., §11.1. Quotient and
remainder give the block count without adding 63 to n. Normalize
the final word into low-first order before checking its unused
bits. A partial length lies in 1 through 63, so shifting by it is
defined. Copy in numeric word order, reversing each word if needed
with the pinned stdlib bit_reverse on scalar UInt64. This is an
involution, so the same helper exports. Construct the new bitset
fully before assigning it. Validation is O(1). Each conversion takes
O(1+words) worst-case time with O(1) scratch beyond the exact result
buffer. On replacement the original buffer also remains live until
the new value is ready.

A hand-written two-word case identifies bits 0, 3, 7, 63, 65 and
68 independently of either conversion. Generate all sizes 0–320
(seed 1601), assign independent single bits and encode both orders
by shifting. Corrupt each individual padding bit in each order and
check unchanged contents. Also try negative lengths, missing and
extra blocks, Int.max and a one-word input with 4,096 reserved
positions. The [external replay](horizon.md#d16) covers valid blocks.
