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

## Induced sorting

Use the SA-IS method of Nong, Zhang and Chan. A suffix is L-type
if it exceeds the suffix one byte later and S-type otherwise. The
last suffix is L-type because the empty suffix is smallest. A seed
is an S-type position just after an L-type one, so seeds are at
least two apart. Suffixes starting with one byte share a bucket,
where the L-type ones come first.

Given sorted seeds, one scan from the left places each L-type
suffix right after its successor is known, and one scan from the
right does the same for the S-type ones. Run this once with seeds
in text order. That sorts the blocks between consecutive seeds.
Name equal blocks alike and distinct ones in order. If names
repeat, sort the suffixes of the name string recursively. Its
order is the order of the seeds. A second induction from the
sorted seeds then gives every suffix.

Each level does O(n+256) work, or O(n) for name strings, whose
symbols are fewer than their length. A level passes on at most
n/2 symbols, so the total is O(n+1) worst-case time and temporary
space with O(log(n+1)) recursion depth. Retain n bytes and two
n-element Int arrays. Require n < floor(Int.max / size_of[Int]())
so n+1 slots fit. All reads and view creation are O(1). Copying
the index takes O(n+1).

Native cases compare both permutations with pinned
stable sorting by direct byte walks. Cover all 3,280 words
through length seven over {0,127,254}, six periods including
the entire byte alphabet, power-of-two boundaries, 384 seeded
lengths (8501) and reversed inputs, guarded Span snapshots,
extreme invalid indices and 65,537 zero bytes. Check that the
snapshot leaves spare input capacity behind. Long Fibonacci,
ruler, periodic and random words pass the linear order check of
[adjacent_lcp](adjacent_lcp.md). Bucket scans
write data-dependent locations, so the baseline stays scalar.
