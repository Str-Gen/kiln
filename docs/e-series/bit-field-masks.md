# Compile-time bit field masks

E004 adds `bit_field_mask[dtype, offset, width]()` for unsigned 8–64-bit
integer scalars, including the target-sized unsigned scalar. Offsets count
from the least significant bit. The compile-time constraints are
`0 <= offset <= bits` and `0 <= width <= bits-offset`. The result has ones at
exactly the positions in the half-open interval [offset, offset+width).
An empty field returns zero, including an empty field at the end of a word.
The full-width field returns the maximum scalar. Other fields use the
low-width mask `(1 << width) - 1` shifted by offset. Specializing the two
endpoint cases avoids undefined full-width shifts. There is no allocation,
mutation, retained state or dynamic error. Constant-time and constant-space
fixed-word operations have compile-time-known inputs and output.

The pinned std.bit.mask provides sign masks and Boolean splats, rather than
contiguous compile-time fields. Native tests compare with independent per-bit
construction for all offsets and widths of 8-bit and 16-bit words and selected
edge/midpoint offsets and widths of 32-bit, 64-bit and target-sized words.
The result is explicitly evaluated at compile time in each specialization.

Reference: [Boost.Integer integer_mask.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/integer_mask.hpp),
Boost Software License 1.0, [superproject and module pins](integer-factors.md).
The reference composes `low_bits_mask_t<width>::sig_bits` with the field offset,
uses `high_bit_mask_t<offset>::high_bit` for one-bit fields, and emits zero for
empty fields without shifting. Compare (bits,offset,width,mask) for all 8-bit
and 16-bit fields in offset then width order; for 32-bit and 64-bit words use
offsets 0, 1, 7, 8, bits/2, bits-1, bits, with widths 0, bits-offset,
(bits-offset)/2 and 1 when possible. Mac arm64 matched all 252 records,
SHA-256 `b3218c070d1f14709d98a94fe505f550040fafcf4d92c2a10583348d86a779b6`.
Six isolated compiles rejected signed and floating types, negative offset,
negative width, a nonempty field at the word end and an oversized width.
AMD verification pending. No runtime timing panel is meaningful for a
compile-time constant mask.
