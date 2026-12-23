# D86 · Adjacent prefix lengths

[Example](../../examples/adjacent_lcp.mojo) · [Native contracts](../../tests/test_adjacent_lcp.mojo)

`adjacent_lcp(index)` borrows a [SuffixArray](suffix_array.md).
The result owns one Int for each nonempty suffix in rank order.
Entry r > 0 is the number of bytes shared at the start of suffixes
r−1 and r. Entry zero is 0 when present. Empty text yields [].

The two-argument overload takes borrowed byte and position Lists
or immutable spans and checks their relationship first. Lengths
must match and fit an array of Int. Invert the permutation while
checking bounds and rejecting every duplicate. Check that the
sequence of (first byte, rank of tail) pairs strictly increases,
assigning the empty tail a rank below every suffix. This implies
correct order even when the candidate permutation is untrusted.
For any two positions, pair order decides the first difference
or requires comparing the two tails by rank. Repetition strictly
shortens both suffixes until a difference or an empty tail decides
the order. Each comparison agrees with lexicographic order. These
conditions are necessary by the same decomposition.

## Linear scan

Use the Kasai scan. Visit positions in text order. Suppose the
current suffix matches its predecessor in k positive bytes.
Dropping the common first byte preserves their order. If k>1
the two tails still share k−1 bytes, so all suffixes between the
tails share those bytes too. This includes the next predecessor.
For k≤1 the lower bound is zero, also valid at rank zero.
Extend this lower bound until mismatch or an end. Each successful
comparison increases a counter that decreases by at most one per
position and never exceeds n. There are also at most n failing
comparisons. Construction and validation take O(n+1) worst-case
time. Scratch beyond the result is O(1) with the index and O(n+1)
with raw positions. No input is changed or retained.

The pinned stdlib supplies List and Span, with no identified
equivalent builder. Tests exhaust every permutation for every
binary word through six bytes, compare direct prefix walks,
exercise unaligned views and derive all answers on 65,537 equal
bytes without quadratic rescans. External comparison is deferred.
