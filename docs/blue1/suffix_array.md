# D85 · Byte suffix array

[Example](../../examples/suffix_array.mojo) · [Native contracts](../../tests/test_suffix_array.mojo)

`SuffixArray(data)` snapshots a borrowed List or immutable Span
of arbitrary UInt8 values. Sort every **nonempty** suffix by
unsigned bytes, a shorter prefix first. No reserved byte or
synthetic suffix is stored. Empty input yields an empty index.

* `len(s)` is both byte count and suffix count. `suffix_at(r)`
  gives the starting offset of suffix rank r. `rank_of(i)`
  gives the rank of the suffix at byte i. Both are zero based
  and require an argument in [0,len(s)).
* `text()`, `positions()` and `ranks()` lend read-only views
  of the bytes, rank-to-position permutation and its inverse.
  End borrows before moving, replacing or destroying the owner.
  Index copies own independent arrays.

Representable integer workspace sizes and successful allocation
are required. The constructor checks size arithmetic before
copying or allocating based on input length.

## Stable rank passes

Apply counting and radix sorting from CLRS fourth edition
chapter 8. Instead of storing suffixes, store their offsets
and integer classes. Width one uses 1+byte so zero sorts
before every real byte. At width w each positive class orders
the next w symbols, truncated at the text end. For offset i
the pair of classes at i and i+w orders twice that many bytes.
Use zero when the second block is missing. In particular a
proper prefix precedes a longer word, even if the longer
word continues with zero bytes.

Stable counting sort by second class and then first class.
Convert counts to exclusive starts and scatter offsets forward,
incrementing the appropriate cursor. This preserves order
within each equal class. Scan the sorted adjacent pairs to
assign consecutive classes, changing number exactly at a
distinct pair. By induction the doubled-width invariant holds.
Terminate on distinct classes or once the whole text fits.
No tie is then possible since suffix lengths differ. A final
pass writes the zero-based inverse permutation, including for
length one. The second-pass input buffer doubles as new
rank storage. No iteration aliases either input with its
scatter output.

At most ceil(log₂ n) rounds for n > 1, each O(n+256) worst
time with fixed alphabet. Total O(1+n log(n+1)) worst time,
O(n+1) temporary and retained space. Retain n bytes and two
n-element Int arrays. Construction also uses one n-element
scratch array and max(257,n+1) counts when n > 1. Require
n < floor(Int.max / size_of[Int]()). Thus n+1 slots fit, as
do any sums of offsets and widths below 2n. All reads and
view creation are O(1). Copying the index takes O(n+1).

Five native cases compare both permutations with pinned
stable sorting by direct byte walks. Cover all 3,280 words
through length seven over {0,127,254}, six periods including
the entire byte alphabet, power-of-two boundaries, 384 seeded
lengths (8501) and reversed inputs, guarded Span snapshots,
extreme invalid indices and 65,537 zero bytes. Check that the
snapshot leaves spare input capacity behind. Counting passes
write data-dependent locations, so the baseline stays scalar.
