# B05 · flat multimap

FlatMultiMap[K,V] owns entries ordered by a pure strict weak <.
Equivalent keys retain insertion order. lower_rank counts keys less
than the query and upper_rank also counts equivalents. Both give zero
on empty. Indexed read returns an owned MapEntry copy, raising for
invalid ranks. erase(first,last) uses a half-open rank interval,
allowing empty intervals. Invalid ranges raise before mutation.
No borrow escapes. Payload independence follows element copies.

Both ranks use FlatMap's binary partition. Each probe halves the
range, O(log(n+1)) comparisons. Insertion at the upper boundary
puts the new owned pair after all equivalents, shifting O(n) entries.
insert_range(entries), also available as a constructor, copies m
entries in any order in O(n+m log(m+1)) time and O(n+m) temporary
space. A stable sort and one merge give the same order as m single
insertions. Erasure swaps each surviving suffix entry into its final rank in
increasing order, then destroys the displaced tail. This preserves
order in O(1+n−first) time and constant scratch, O(1) for an empty
range. No repeated middle pops. Scalar swaps respect generic ownership.
Construction, len and move cost O(1). Read costs O(1) plus copying.
Retained List storage and whole-map copy are O(capacity+1), plus
element costs. Tests use builtin/sort.mojo stable sorting of tagged
IDs and linear rank counts.

[Boost replay and timings](references.md#b05)
