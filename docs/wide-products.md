# Wide integer products

## Checked multiply-add

`checked_multiply_add(x, y, z)` computes the
mathematical product plus offset in each Int128
lane. All operands have the same type and width.
One out-of-range final value raises
`WideIntegerError.overflow` for the whole call.
For example, the signed minimum times −1 plus
−1 yields the signed maximum. The scalar spelling
uses width one. Values are independent and no
input is mutated. Time is O(w) for w lanes with
constant scratch in addition to the result.

The unsigned product of the magnitudes has four
base-2^64 digits. Add the upper digit of the low
partial product to the lower digits of both cross
terms, then pass that sum's carry to the two
upper digits. The middle sum needs at most 66
bits. All contributions to the high word are
nonnegative and the full product is below 2^256.

For signed inputs any nonzero high word forces
overflow. A positive product could at best be
reduced to 2^127. A negative one could at best
be increased to −2^127−1. Otherwise equal signs
require room for the offset within the signed
limit for that sign. Opposite signs give the
difference of the magnitudes and the sign of the
larger. The difference fits whenever the offset
dominates. In the remaining case compare the
difference with the appropriate limit. Form the
signed result by reinterpreting the low bits so
the signed minimum requires no signed negation.

The same API accepts UInt128 groups. The upper
word must be zero and the lower word at most
`UInt128.max - z`. These conditions are necessary
and sufficient because both summands are nonnegative.
