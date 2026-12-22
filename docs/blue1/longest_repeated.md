# D88 · Longest repeated byte substring

[Example](../../examples/longest_repeated.mojo) · [Native contracts](../../tests/test_longest_repeated.mojo)

`longest_repeated(index)` borrows a [SuffixArray](suffix_array.md)
and returns an optional RepeatedSubstring containing two starts
`first < second` and a positive `length`. Take half-open slices
of the indexed text starting at those offsets. They may overlap.
The result holds only integers. Keep the corresponding bytes if
the witness must be read after destroying the index.

Choose the maximum length, then the lexicographically least byte
sequence at that length, then its first two occurrences in text
order. Empty or all-distinct bytes yield None.

## Correctness and cost

A repeated substring prefixes two different suffixes. Every suffix
between them in sorted order also has this prefix, so at least one
adjacent pair witnesses that length. Conversely any positive
[adjacent common prefix](adjacent_lcp.md) is a repeat. Thus their
maximum is optimal. The first maximal entry belongs to the least
optimal string in suffix order. Starting one rank before that entry,
collect the two smallest offsets across the full run of consecutive
maxima. All share exactly the chosen prefix, and neither neighbor
outside the run can share it. This matters when more than two suffixes
match and the earliest positions are far apart in rank order.

Worst-case O(n+1) time and O(n+1) temporary Int storage for prefix
lengths, in addition to the prebuilt index. No input mutation or
suffix copies. Tests compare all pairs on every ternary word through
eight bytes, seeded inputs and explicit ties. They validate both
spans on periodic words of 65,537 bytes. The pinned stdlib supplies
the backing containers. No direct stdlib or Boost counterpart was
identified.
