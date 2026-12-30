# D87 · Indexed occurrences

[Example](../../examples/suffix_range.mojo) · [Native contracts](../../tests/test_suffix_range.mojo)

`suffix_range(index, pattern)` borrows a [SuffixArray](suffix_array.md)
and an immutable span or List of bytes. It returns the half-open
rank interval [lo,hi) of indexed suffixes beginning with the
pattern. A miss returns the insertion rank twice. Empty text
always gives (0,0). An empty pattern matches all indexed suffixes,
yielding (0,n). A suffix at offset n is never stored.

`suffix_occurrences` materializes the matching offsets in suffix
order, including overlaps. For an empty pattern only, return
all n+1 boundaries in ascending order, including n even for empty
text. This matches the boundary set of [KMP](../kmp.md). The new
List owns its values and outlives the inputs. No operation changes
either argument.

## Ordered search

Compare a suffix with the pattern through the shorter length.
A strict shortfall of the suffix counts as less. Equality over
the entire pattern ignores any remaining suffix bytes. Equivalently
truncate all suffixes to m pattern bytes, preserving sorted order.
A lower-bound search partitions less from equal-or-greater. The
second search starts at the lower bound and partitions equal from
greater. Each step discards a half containing no possible boundary,
preserving the boundary in the closed interval [lo,hi].

On a plain `SuffixArray` the two searches take
O(1+(m+1) log(n+1)) worst-case time and O(1) scratch. Empty pattern takes O(1). Materializing k offsets
adds O(k+1) time and storage. Build cost is separate.

`SuffixSearchIndex(index^)` takes over a suffix array and adds two
Ints per suffix in O(n+1) time. The same functions accept it and
return the same results in O(1+m+log(n+1)) worst-case time. As in
Manber and Myers's search, each midpoint of the fixed search tree
stores its common prefixes with both ends of its rank interval.
Compare that length with the longer match among the ends. A
larger or smaller one decides the half without reading the
pattern. An equal one resumes after the matched bytes, so every
matched byte raises the maximum for good. `index()` lends the
suffix array.

The pinned
Span.binary_search_by supplies a matching rank when one exists.
Tests check this overlap, compare sorted offsets with KMP, and
count lesser and equal prefixes independently for both boundaries
over all binary texts through length eight and patterns through
five. Additional probes cover random substrings, misses between
groups, long uniform runs, guard bytes and unsigned byte order.
