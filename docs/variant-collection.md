# A collection of typed segments

`VariantCollection[Int, String]` owns one contiguous list of integers
and one of strings. Use the zero-based segment number at compile time.
This keeps each stored value in its original type. Insertion order
is preserved within each segment. The collection has no combined
insertion order. It supports repeated types at distinct indices.

```mojo
from datastructures import VariantCollection, on_segment

var rows = VariantCollection[Int, String]()
rows.append[0](3)
rows.append[0](-5)
rows.append[1]("")
var removed = rows.remove_if(
    on_segment(lambda (x: Int) -> Bool: x < 0),
    on_segment(lambda (s: String) -> Bool: s.byte_length() == 0),
)
print(removed, len(rows))
```

This removes two records and leaves the integer 3.

| Operation | Work | Example |
|---|---|---|
| `append[i](value)` | Amortized O(1), with a possible move of segment i | [Build](../examples/variant_collection.mojo) |
| `count[i]()`, `segment[i]()` | O(1) | [Edit a borrowed span](../examples/typed_segment.mojo) |
| `visit(...)` | O(k + n) plus callback work | [Dispatch by type](../examples/visit_segments.mojo) |
| `remove_if(...)`, `extract_if(...)` | O(k + n) plus predicate and value operations | [Remove by type](../examples/remove_segment_if.mojo) |

Here k is the number of segments and n is the total number of
values. `len(rows)` sums the k sizes. `clear()` releases the values
and retains the allocations. Each type must be movable and
deinitializable. Copies are available if every type can be copied.
Indexing a borrowed segment follows normal Mojo span bounds and
mutability rules. End the borrow before structurally changing or
moving the owning collection.

## Callbacks and selection

Wrap each nonraising callback with `on_segment`. Supply exactly
one per segment, in declaration order. The callback borrows a
concrete value and can capture state. `visit` discards its result.
For selection, return `True` on a match. Both operations call
the predicate once per value and preserve the order of survivors.

`remove_if` drops matches and returns their count. It needs O(1)
temporary space per active segment. `extract_if` returns the matches
as another collection with the same segment types. It moves the
values, including move-only records, and preserves their relative
order. It uses at most one original segment of temporary storage
in addition to the resulting collections.

[Lifetime checks, Boost comparison and timings](f-series/review-wave47.md)
