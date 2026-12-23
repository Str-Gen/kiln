# D70 · Wavelet matrix

[Example](../../examples/wavelet_matrix.mojo) · [Native contracts](../../tests/test_wavelet_matrix.mojo)

`WaveletMatrix[bits](values)` indexes a borrowed List or
immutable Span of UInt64 values. The compile-time width
defaults to 64 and must be 1 through 64. Reject input values
needing more bits. Empty input is valid. Own the resulting
[bit ranks](bit_rank.md) independently of the source.
Copies are independent. There is no mutation API or escaping
borrow. All queries require 0 ≤ start ≤ end ≤ n.

* `len(index)` reads n in O(1).
* `count_less(start,end,upper)` counts values below upper.
* `count_equal(start,end,key)` counts occurrences of key.
* `count(start,end,low,high)` counts values in [low,high).
  Reject high < low. Any UInt64 threshold is valid, including
  beyond a narrower indexed alphabet. Empty intervals give
  zero. Use count_equal for UInt64.max without a successor.
* `kth(start,end,k)` reads the value of zero-based rank k
  in ascending order, counting duplicates separately. Reject
  negative or missing ranks, including any rank on an empty
  interval.

## Stable partition and bounds

At each level record the current bit in positional order and
stably place all zeros before all ones for the next level. Start
at the most significant bit. Write R(i) for the number of ones
before i, and Z for the total number of zeros. The zeros in
[l,r) reach [l−R(l),r−R(r)) and the ones reach
[Z+R(l),Z+R(r)). Stability means both images are contiguous.
Following a key bit selects exactly the elements still matching
its prefix. On a one, every discarded zero is strictly smaller
regardless of lower bits. Their accumulated count and the final
window length give strict rank and equality. Subtract two strict
ranks for [low,high). For selection, the zeros are the first group
in numerical order among candidates. Follow that group when it
contains k. Otherwise skip its size, set the answer bit and follow
the ones. No step shifts by 64 or needs a sentinel above UInt64.max.

For b bits and n values, build in O(b(n+1)) time. Two n-element
buffers and one transient rank construction use O(n+1) scratch,
independent of input spare capacity. Check the permutation byte
bound before allocating. Each [BitRank](bit_rank.md) stores packed
words and a sample every eight words. Thus storage and copy use
O(b(1+⌈n/64⌉)) words and work. Every query uses O(b) worst-case
time and O(1) scratch because rank and total ones take bounded
work. Compare the comparison-based [merge-sort tree](merge_sort_tree.md)
for ordered types outside this unsigned domain.

## Review

Exhaust all 5,461 arrays of length 0 through 6 over four symbols,
all positional windows, valid ranks and threshold pairs through
5, using pinned sort and direct filters. Exercise nine more widths
from 1 through 64 on 1,025-element inputs (seed 7001), including
duplicates, extrema, overreserved Lists, subspans, empty, inverted
and out-of-range windows and rank sample boundaries. Cross-check
against D69, test source and copy isolation, and verify both sides
of the rank inequality. No pinned stdlib wavelet matrix or matching
Boost component identified. See [measurements](horizon.md#d70).
