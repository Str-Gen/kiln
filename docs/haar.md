# Packed Haar transforms

## E385 · Analysis

`haar_analysis[width](samples)` borrows n binary64
samples. It returns an independent list of length n.
For each successive pair a,b store (a+b)/√2 in the
low band and (a−b)/√2 in the detail band. The low
band comes first. When n is odd, its last slot
contains the unchanged final sample. Thus the split
is ceil(n/2). Empty maps to empty, a singleton to
a copy. The two rows of the pair matrix are
orthonormal and the carry is an identity, so the
transform preserves energy in exact arithmetic.

Choose width 1, 2, 4 (default), 8 or 16. One uses
scalar pairs. Larger widths gather successive pairs
with two unaligned contiguous loads and two static
permutations. Both loads and the two stores fit by
the count of remaining pairs. Finish with scalar
pairs. Work and output are O(1+n) with O(width)
scratch. There is no input mutation or retained
borrow. Reject nonfinite input with
`HaarError.nonfinite` and an overflowing normalized
result with `HaarError.overflow`. Report the first
failing pair, then the carry, with no partial output.

Multiply by the rounded reciprocal square root after
addition or subtraction. For an overflowing intermediate
retry with halved operands and twice that constant.
Halving is exact for both large terms when a sum of
finite doubles overflows. Preserve other lanes.
Subnormal outputs may round or vanish, and the final
multiplication is subject to ordinary binary64 rounding.

[Signed details](../examples/haar_analysis.mojo) · [Tests](../tests/test_haar_analysis.mojo)
