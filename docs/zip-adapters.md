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

## F227 · Shared-owner traversal

[Example](../examples/shared_traversal.mojo) · [Tests](../tests/test_shared_traversal.mojo)

`SharedTraversal(items^)` takes an entire list, including empty,
and holds one shared allocation for its descriptor. No element moves
or copies. Each cursor copy takes a share and starts at the same
logical position. Advancing either cursor leaves the other unchanged.
The private list never resizes. A cursor can outlive its creator.
Unlike [indirected](bounded-selection.md#f212--indirect-reads),
the cursor itself keeps the storage alive.

`len` and both `bounds()` fields give the exact remaining count.
Index zero refers to the next item. Invalid indices, including all
indices on exhaustion, raise `ViewError.index_out_of_bounds`.
`__next__` advances by one or permanently raises `StopIteration` at
the end. Indexing and direct traversal lend immutable references
tied to the cursor. Finish borrows before moving or replacing it.
For copyable values standard `next` can return an owned copy.
A borrowed loop walks an independent cursor. A consuming loop takes
the current cursor. Neither restarts at the beginning.

All operations above have O(1) time and space excluding element
costs. Walking r items takes O(1+r). The allocation and list buffer
are shared, so even exhausted cursors keep the original capacity
live. Releasing the last share destroys all n original elements
once in O(1+n) time. Earlier releases cost O(1).

## F228 · Fallible indexed projection

[Example](../examples/project_indexed.mojo) · [Tests](../tests/test_project_indexed.mojo)

`project_indexed(view, function^)` takes a callback and retains
the input [IndexedView](lazy-ranges.md) borrows. Constructing the
cursor makes no calls. `pull()` invokes the callback once with the
current logical label and a borrowed value, then transfers its
result into a present optional, even for move-only results. If the
call raises, the cursor keeps its position for a retry. Side effects
of that attempt remain. `skip()` advances without a callback and
returns true. At the end or on an empty view, `pull` returns None
and `skip` returns false, with no side effects.

`position()` counts successful pulls and skips from zero, independent
of the starting label. `len` is the remaining length. Only positions
below the original length ask the view for a label, so no one-past-end
label needs to fit even when the last label equals Int.max. Each
operation costs O(1) plus callback and move costs. A pass with n
positions and f failed attempts costs O(1+n+f) plus those costs.
State is O(1) excluding captured storage. Keep source and captured
origins live until the last use. For pure numeric transformations
[the existing lane adapter](lazy-ranges.md) can evaluate groups ahead.

## F345 · Padded triples

`padded_zip_three(a, b, c, fills=(x, y, z))` takes three fills and
borrows three spans or three strided views. The columns and fills
may have different types. Each fill matches its column. A row is
an owned tuple copied left to right, using the corresponding fill
only where the column has ended. Equal indices on reversed columns
still refer to logical positions. Copies of the view copy the fills
and preserve all borrows. Borrowed iteration leaves the fills in
the view. Consuming iteration moves them.

The length is the maximum of the three lengths. Three empty columns
give zero rows. The [padded pair](#f225--padded-zip) bounds, errors,
lifetime rules and costs apply with one more column. Each selection
checks its own logical length before computing a physical index.
Construction, indexing, length, copying and pulling use O(1) time
and space plus element costs. A complete iteration uses O(1+n) time
at maximum length n and O(1) auxiliary space.

## F346 · Multiway zip

`zip_columns(columns, policy=ZipPolicy.shortest)` borrows a span of
lists with a common element type, including move-only elements.
The column count is known at run time. Zero columns yield no rows.
The default stops at the shortest column. With `ZipPolicy.equal`,
reject unequal lengths with `ViewError.length_mismatch` before
accessing cells. Use O(1+c) construction time and O(1) space
for c columns.

`rows[i]` selects a row and `row[j]` borrows the original cell
at column j, position i. Both reject negative or out-of-range
indices with `ViewError.index_out_of_bounds`. The chosen height
is at most every initial column length. Rows borrow the outer list
descriptors and preserve the span's mutability. Copies alias the
same columns. Keep the outer storage stationary. Finish using any
cell borrows before changing a column's length.

The height is fixed at construction, including for the equal policy.
If the owner changes an inner list before the next cell access, the
row sees its current contents. A missing cell after a shrink raises
the same bounds error. Growth cannot add more rows to this view.
Check each column's current length before indexing into it.

Length, row access, cell access, iteration steps and copies cost
O(1) time and space. Cursors have exact bounds and remain exhausted.
Borrowed iteration keeps the view live. Consuming iteration moves
the view into the cursor. Visiting all cells takes O(1+rc) time
and O(1) space for r rows.

## F347 · Padding policies

`padded_columns(columns, policy^)` takes a `ColumnPadding` policy and
borrows a span of lists of its copyable `Element` type. The convenience
form `padded_columns(columns, fill=x^)` takes a constant fill value.
No columns or all empty columns give no rows. The longest initial
length fixes the height. The outer storage must stay stationary.
An inner list can change length between reads as in
[zip_columns](#f346--multiway-zip).

Indexing and iteration produce owned lists. At row i, visit columns
j from left to right. Copy the current cell when present. Otherwise
call `policy.fill(i, j)` once and take the result. The constant form
copies its fill. Accessing a row again repeats this work. Invalid
indices raise `ViewError.index_out_of_bounds` before any calls.
Cursor bounds are exact. Exhaustion and view construction make no
fill calls. A view copy copies the policy. Borrowed iteration keeps
it in place and consuming iteration moves it into the cursor.

For c columns and r rows use O(1+c) construction time, O(1) view
storage, O(1) length and copy costs, O(1+c) time and owned output
per row, O(1+rc) time per traversal and O(1) additional space.
These bounds exclude policy and element costs. A policy must leave
the inputs unchanged during row creation.

## F348 · Bounded row projection

`project_rows_into(view, output, transform, start=0)` borrows an indexed
row view, a disjoint mutable output span and a transform. Use
`type_of(view).Row` as the callback argument type. Start at a logical
row in [0,len(view)] or raise `ViewError.invalid_start` before any
effects. Write at most min(len(view)−start, len(output)) consecutive
results at output position zero and return the number written. Neither
an empty page nor start at the end calls the transform or padding
policy. Resume at start plus the returned count. Leave later output
cells untouched.

Produce one row, call the transform once with that borrowed row, then
replace one initialized output cell by moving in the result. If the
transform raises, propagate the error and keep the completed prefix.
The failing slot and later cells remain unchanged. Other callback
effects remain. Do not resize or replace sources during a call.
For k chosen rows use O(1+k) work plus row creation, transform and
assignment costs, holding one row and result at a time.

`project_three_into[width](triples, output, operation, start=0)` uses
the same paging rules for numeric padded triples. The
`LaneTripleTransform` must act independently on corresponding lanes
with no side effects. Associated First, Second, Third and Output
dtypes must match the spans. Each width w call does O(w) work and
agrees lane by lane with width one. Use powers of two through 64,
default one. A full output group can straddle a source end. Load
only live lanes over the corresponding fill. Process the final
short output group scalarly. With width w this takes O(1+k) time
and O(w) scratch. Every output lies in one full group or the tail,
and no group extends past the requested page.

Choose a movable, deinitializable output type for scalar projection.
With a throwing callback the function uses Mojo's general error type,
including a wrapped invalid-start error. Numeric projection uses
typed `ViewError`. When the callback argument type embeds the origin
of local column storage, Mojo 1.3.0 can report aliasing between the
view and callback. Accept the columns by immutable parameter and
form the view and callback in that scope, as in the
[paging test](../tests/test_project_rows.mojo).
