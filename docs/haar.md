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

## E386 · Synthesis

`haar_synthesis[width](bands)` accepts any finite
packed vector. The first ceil(n/2) values are lows.
Take low l and detail d in corresponding positions and
emit (l+d)/√2 then (l−d)/√2. Restore any unpaired low
as the final sample. This is the transpose of E385,
its inverse in exact arithmetic. Both use the same
pair primitive because the pair matrix is symmetric.
Two static interleaves undo the original permutation.

Width choices, ownership, empty and singleton behavior,
error order and asymptotic costs match E385. The input
can include edited coefficients. Reconstruction can
overflow even if all coefficients fit.

[Edited detail](../examples/haar_synthesis.mojo) · [Tests](../tests/test_haar_synthesis.mojo)

## E387 · Multilevel decomposition

`HaarPyramid[width](samples, levels=-1)` owns an
independent packed transform. Use −1 to continue until
at most one low remains. A specific depth must be
between zero and this maximum inclusive. Reject any
other value with `HaarError.level`. Empty and singleton
have maximum depth zero. Even the identity at depth
zero checks all samples for finiteness. Propagate E385
errors from each level in increasing order.

With input length n, the active prefix at depth k
has size nₖ = ceil(n/2ᵏ), zero for empty input. Each
step replaces only the preceding prefix with the
next low and detail bands. Outside that prefix all
earlier details remain unchanged. Consequently the
packed order is the deepest approximation followed by
details from coarsest to finest. For n > 0 use
1 + ((n−1) >> k) to find nₖ without rounding overflow.

* `len(p)` and `p.levels()` give n and the depth.
* `p.coefficients()` and `p.approximation()` borrow
  all coefficients and the final low band respectively.
* `p.detail(k)` borrows [nₖ,nₖ₋₁) for 1 ≤ k ≤ depth.
  Any other index raises `HaarError.level`.

These queries take O(1). The immutable spans require
the original pyramid to remain alive and unchanged.
Copying the pyramid duplicates the storage. The
`reconstruct()` method returns a new list by applying
E386 to each prefix in reverse order. It preserves
the pyramid and spans, including on overflow. Empty
gives empty. The geometric sum of prefix lengths is
less than 2n plus the depth. Analysis, reconstruction
and copy each take O(n+1) time and space. Orthogonality
follows by composition, with each step an identity on
the untouched suffix.

[Level example](../examples/haar_pyramid.mojo) · [Tests](../tests/test_haar_pyramid.mojo)

## E388 · Thresholded reconstruction

`p.threshold(cutoff)` returns a new signal. Zero any
detail with magnitude at most cutoff, across **all**
levels. Keep larger details untouched. In soft mode
`p.threshold[True](cutoff)` additionally reduces every
retained magnitude by cutoff without changing sign.
Both modes preserve the full approximation, the
stored coefficients and all outstanding borrows.
Require a finite, nonnegative cutoff, else raise
`HaarError.threshold` even for empty input. A valid
empty operation gives empty. Propagate reconstruction
overflow. At depth zero the output copies the input.

Read each detail once as its band enters the synthesis
kernel, applying the chosen policy in registers. Two
separate output buffers alternate. Every even level has
at most ceil(n/2) outputs. Level one is odd and writes
the final n samples. Only the original approximation
needs an initial copy for a multilevel reconstruction.
A single level writes the output directly.
Costs remain O(n+1) time and space. Orthogonality
means the squared difference between the original
and edited signal equals the sum of squared coefficient
changes in exact arithmetic. Ties use the stored
binary64 magnitudes.

[Hard and soft filtering](../examples/haar_threshold.mojo) · [Tests](../tests/test_haar_threshold.mojo)
