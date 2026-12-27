# Checked integer fields

Run `pixi run example-endian` to [update a length-prefixed record](../examples/endian.mojo).
Import `load_integer`, `store_integer`, `swap_byte_order` and `EndianError`
from `datastructures`. Use the pinned `std.sys.Endian` constants `.big`
or `.little`. For example, `load_integer[.int16, .big](data, 1)` reads
a signed two-byte field beginning at the second byte.
`store_integer[.uint32, .little, bits=24](data, value, 1)` writes three
bytes at that same offset. Offsets default to zero and are relative to
the borrowed span.

The dtype selects a signed or unsigned 16-, 32-, 64- or 128-bit scalar. Its
default field width is its native size. A 32-bit type can request
24 bits. A 64-bit type can request 40, 48 or 56 bits.
For b bits, unsigned values range from 0 to 2^b−1 and signed two's
complement values from −2^(b−1) to 2^(b−1)−1. Loads return an independent
scalar, sign-extending or zero-extending the wire value. Stores take a
value of the requested type. No truncation check can recover bits
already discarded by a caller's narrowing conversion.

A negative offset or insufficient bytes (including an empty span)
raises `EndianError.out_of_bounds`. Bounds take precedence over
`EndianError.out_of_range` for unrepresentable field values. Validate
before touching the destination. Check offset against length minus
field size so that even Int.max cannot cause addition overflow.
Loads only read. Stores change exactly the field. No operation retains a
borrow, reallocates or invalidates any view.

`swap_byte_order[32](data)` converts between orders in place. Select
16, 24, 32, 40, 48, 56, 64 or 128 bits. Empty is a no-op. An incomplete final field
raises `EndianError.partial_field` before any swap. There is one mutable
span, so exact source/destination overlap is intentional. There is no
separate partially overlapping destination. Each complete field is
reversed once, preserving field order. The processed prefix is converted
and the rest untouched after every step. This is the loop invariant
method of CLRS, fourth edition §2.1. Single fields require constant work
and space. A full conversion takes Θ(n+1) time for n bytes, optimal
when every field can change, and constant scratch at fixed width.

## Layout and conversion

For an n-byte wire field, byte i by increasing significance lives at
offset i in little endian and n−1−i in big endian. Map those bytes to
the corresponding positions of a native register using Endian.native().
A register bitcast preserves all bits without assuming the input pointer
is aligned. For signed b-bit loads initialize any extra bytes to 255 when
the high wire byte has its top bit set and zero otherwise. This
subtracts 2ᵇ from the unsigned interpretation when the sign bit is set.
Stores invert the mapping, omitting only redundant extension bytes
after checking the range. No unaligned integer pointer is formed.

For larger arrays try `swap_byte_order[32, simd_width_of[UInt32]()](data)`
with `simd_width_of` from `std.sys`. Width counts fields and must be a
positive power of two. Width one is the default. For two-, four-, eight- and
sixteen-byte fields, complete groups are loaded and stored with byte
alignment. A register bitcast groups consecutive bytes into integer
lanes, and byte_swap reverses each lane independently. This gives
the same permutation on either host order. The prefix ends at the
greatest whole block length. Remaining complete fields use scalar
swaps. Packed fields use the shuffles below. The routine uses
O(width) temporary bytes, no heap allocation and no worker threads.

## Consecutive integer fields

The [batch example](../examples/endian_batch.mojo) reads and writes
signed 40-bit fields. Use `load_integers[.int64, .big, 4, bits=40](data)`
for an independent list decoded from the complete span and
`store_integers[.int64, .big, 4, bits=40](data, values, offset)`
to update a range in place. The optional byte offset defaults to zero.
Both apply the scalar format rules above. Choose widths 1 (default),
2, 4, 8 or 16. Use a subspan for an offset load. Neither operation
retains a borrow or moves the input. Existing views of the destination
observe the successful update.

- A partial last field raises `EndianError.partial_field` before
  checking the output size. An unrepresentable list byte count
  raises `out_of_bounds`. Empty input returns an empty list.
- Stores check that the offset lies in [0,len(data)] even for empty
  input. Compare count to remaining bytes divided by field size
  before multiplying. Insufficient space raises `out_of_bounds`.
  Then validate every packed field, reporting `out_of_range` before
  writing any byte. Left shift and shift back by the number of
  extension bits. This restores all bits exactly iff the value fits.
- Both operations take O(k+1) worst-case work and O(width) temporary
  values for k fields. Loads allocate k results. Stores allocate no
  output. [Record cursors](records.md) also accept a count of fields.

### Packed SIMD groups

Let n be the wire size (3, 5, 6 or 7), s the register size (4 or 8),
w the width and h = sw/2. Then h < nw < 2h. Two h-byte windows at
offsets 0 and nw−h cover every byte of the group and touch nothing
outside it. Concatenate the windows. Byte i of the input appears at
index i for i < h and at i + sw−nw otherwise. A compile-time shuffle
maps these indices into the low n bytes of each native lane in the
requested byte order. Shifting left and back fills the high bits
according to signedness.

The inverse map populates each window from its destination byte's
rank in the field. Thus the same byte reaches both copies of every
overlap. For in-place reversal the map selects n−1−j for byte j
of the same field. Complete both reads before either store. This
preserves the unprocessed suffix and makes the last complete group
safe even when no padding follows it.

## Validation

For [128-bit words](integer-128.md#interchange), use a complete
sixteen-byte field. Run `pixi run test-endian-128` for offset,
reversal, batch and [record](records.md) checks.

`pixi run test-endian` checks literal fields, two's complement extrema,
alternating bits and deterministic random data. For native widths it
compares with SIMD.from_bytes on fixed arrays and with byte_swap in
the opposite order. The independent model packs and extracts bytes
by shifts and computes signed 24-bit expectations by subtraction.
Tests include guard bytes, all truncations, invalid offsets, unaligned
subspans, complete-vector boundaries, odd tails and rejected mutations.
See the [Boost.Endian procedure](references.md#boostendian-integer-fields)
and [single-field and bulk measurements](algorithm-benchmarks.md#integer-fields).

For an additional exhaustive check outside the default suite, iterate x
from 0 through 16777215. Set s to x below 8388608 and x−16777216 above
or at that boundary. In a five-byte buffer with guards 99 and 77, store
s as signed big-endian at offset one. Compare all three bytes to shifts
of x by 16, 8 and 0 masked with 255, then read back unsigned and require
x. Store x as unsigned little-endian at the same offset, check the
opposite byte order and read signed to require s. Verify both guards
on every iteration.
