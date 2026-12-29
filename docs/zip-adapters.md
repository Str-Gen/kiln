# Zip and traversal adapters

These adapters extend [lazy ranges](lazy-ranges.md) with additional
length policies and ownership choices. For borrowed inputs, finish
using views, iterators and derived references before moving, resizing
or destroying any source. Costs below exclude element operations.

## F225 · Padded zip

[Example](../examples/padded_zip.mojo) · [Tests](../tests/test_padded_zip.mojo)

`padded_zip(a, b, left_fill=x^, right_fill=y^)` takes the two fill
values and borrows two spans or two strided views. It yields owned
pairs, copying the left value first. Logical position i on each side
selects its source cell when i is within that side's length and its
fill otherwise. Both inputs empty give an empty view. A single empty
side uses its fill throughout. Each borrowed cursor starts at zero
without copying fills. Copying a view copies both fills and retains
the same borrows. Consuming iteration transfers them to the cursor.

For lengths n and m, the common domain is 0 ≤ i < max(n,m). `len`
is constant time. Indexing outside the domain raises
`ViewError.index_out_of_bounds`. Iteration advances one position
per pair and remains exhausted after the last. As each source
position is computed only inside that side's logical bounds, this
also works with negative strides and empty slices. Construction,
copying, random access and a pull take O(1) time and space. A full
traversal costs O(1 + max(n,m)) with two values per output.

`padded_zip_lanes[w](pairs, operation^)` takes an independent
[LanePairTransform](lazy-ranges.md#independent-simd-lanes). The
dtypes must match and w must be a power of two through 64, default
one. The single-pass result borrows both sources. A full input group
uses the strided load, a wholly missing one broadcasts the fill,
and a crossing group loads only live positions over the fill. The
final short output group uses scalar calls. A pull can compute up
to w results, so the policy must be pure. `collect()` drains exactly
the remaining r items, including buffered lanes, to a fresh list
in O(1+r) time and space. Empty drains produce an empty list.
The iterator holds O(w) scratch and does O(1+max(n,m)) total work.

## F226 · Three-way zip

[Example](../examples/zip_three.mojo) · [Tests](../tests/test_zip_three.mojo)

`zip_three(a, b, c)` borrows three spans or three strided views.
The shortest policy yields the common logical prefix, empty when
any input is empty. With `policy=ZipPolicy.equal` the three lengths
must agree or construction raises `ViewError.length_mismatch` before
reading any element. Both policies use the same domain check, exact
bounds and exhaustion behavior as padded zip.

Each row holds three independent references. `first()`, `second()`
and `third()` retain their respective input mutabilities, even for
move-only fields. Use immutable spans for overlapping inputs.
Copies of a row or view alias the original cells. A borrowed iterator
also depends on its view. Consuming iteration moves the view state.
No elements are copied. Any valid i is less than all three lengths,
so each column's existing stride invariant covers the corresponding
physical position. Construction, copying, `len`, indexing, pulling
and accessing a column take O(1) time and space. A full traversal
costs O(1 + min(a,b,c)) time for lengths a, b and c.
