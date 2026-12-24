# Stable prefix selection

[partial_sort_copy](../src/datastructures/partial_sort_copy.mojo) keeps
the first k values of a stable sort while reading a finite stream once.
The [example](../examples/partial_sort_copy.mojo) also selects from
a borrowed span. To partition the input itself use
[selection](selection.md). For full floating-point or byte string
ordering see [radix ordering](radix-ordering.md).

## Calling conventions

- `partial_sort_copy(source, k)` uses `<`. Pass a third argument
  `less(a, b)` for a custom strict weak ordering. Use case-independent
  or key-based ties freely. The earliest records win at the boundary.
  Ordinary floating-point `<` requires inputs without NaNs.
- For a mutable `Iterator` and k > 0, read through `StopIteration`.
  Require the number of records to fit in `Int`. An iterator yielding
  owned values can supply move-only records. A borrowed iterator that
  conforms to the pinned `Iterator` trait materializes owned elements
  for this call. For instance `iter(list^)` drains a
  [ForwardList](forward-list.md) and `iter(list)` keeps a list of
  copyable elements intact.
- A read-only span preserves the caller's records and copies each
  admitted value. For `Int` with the default ordering, select compile-time
  `width` 1 (default), 2, 4, 8 or 16. The scalar path handles all
  comparators and supports nonnumeric values.
- The result is a new `List` of length min(k, n) in sorted order.
  No borrows into the source survive the call. An empty input or
  k = 0 gives an empty result. A negative k raises
  `SelectionError.invalid_count`. Neither k = 0 nor a negative k
  advances the iterator. A large k does not trigger a k-element
  allocation before the input arrives.

## Invariant and cost

Attach the encounter number to each admitted record. If a precedes b
in the input, a wins exactly when `less(b, a)` is false. If a came later,
it must be strictly better to win. This gives a strict total ordering on
entries with a single element comparison. Use the existing heap
operations from [selection](../src/datastructures/selection.mojo),
following CLRS, *Introduction to Algorithms*, fourth edition, Sections
6.2 through 6.5.

Collect the first k entries, then build a max-heap bottom up. Its root
is the worst selected record. A subsequent record outside the cutoff
cannot belong to the first k. A strictly better record displaces the
root, and sifting down restores the invariant. A tie always loses
because the newcomer has a later encounter number. The cutoff therefore
never increases. Finally heap-sort the retained entries, including
the case where the stream ended before filling the heap. Move out
the records in ascending order.

The `Int` SIMD path compares a complete group with a snapshot of the
cutoff. Every clear lane is safely excluded by monotonicity. Check
candidate lanes again in encounter order as earlier lanes can lower
the cutoff. Loads require a full group, support unaligned starts and
leave the tail to the scalar loop.

For k > 0 and h = min(n, k), construction costs O(h), scanning costs
O(n + n log(1+h)) in the worst case and final sorting costs
O(h log(1+h)). Total work is O(1 + n log(1+h)) with constant-time
element operations. Auxiliary storage and output each use O(1+h)
space. k = 0 and invalid requests take constant time.

[Tests](../tests/test_partial_sort_copy.mojo) use the pinned sort and
`BinaryHeap`, counting iterators, tagged ties, tails and destruction
probes. See the [Boost.Range comparison](references.md#ordering-and-index-panels)
and [measurement record](f-series/review-wave05.md).
