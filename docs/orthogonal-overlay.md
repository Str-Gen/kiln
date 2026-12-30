# Orthogonal polygon overlays

`OrthogonalPolygonSet` owns the filled area of one or more
axis-aligned polygons. It can hold holes, islands and
disconnected parts. Results are sets of positive-area cells.
A contact along a shared side or at one vertex alone has
zero area. A retraced bridge contributes no boundary.

## E317 · Construction

Use the existing integer `IntPoint` and `IntRect` types.
Require both coordinates in [−10⁹,10⁹] as for
[rectangle measures](blue1/rectangle_union.md). All
constructors borrow their inputs. Mutating or destroying
an input never invalidates a set. No operation changes
either operand. Copying costs O(1+r) time and storage
for r canonical rectangles. Moving costs O(1).

* `OrthogonalPolygonSet()` is empty in O(1).
* `OrthogonalPolygonSet(rings)` takes a list of point lists.
  Each ring has at least four supplied vertices. Connect
  the last to the first. All edges must be horizontal,
  vertical or zero length. Ignore orientation and fill by
  parity across all walks, including self-intersections.
  Duplicate rings cancel. Nested rings give alternating
  holes and islands.
* `OrthogonalPolygonSet.from_rectangles(rectangles)` takes
  a list of rectangles. Check both corners and require
  left ≤ right and bottom ≤ top. Ignore zero area. Take the
  union, so repeated rectangles are harmless.

Both list forms accept empty input. Construction raises
`OrthogonalError` on `short_ring`, `diagonal_edge`,
`coordinate_out_of_range`, `reversed_rectangle` or
`storage_bounds` for an oversized workspace. Allocation
itself must fit available memory.

## Representation and invariants

Store strictly ordered nonoverlapping x strips. Each
strip references a packed sequence of strictly increasing
y endpoints in pairs and caches their total occupied height.
Each pair also stores the height covered below it in its strip.
Intervals include their lower end
and exclude their upper end. Join touching intervals and
merge adjacent strips with identical sections. Skip empty
strips. These rules give a unique decomposition, so exact
equality compares strips and endpoints in O(1+r+s) time
for sets of r and s tiles. Empty sets compare equal.

For rings, sort the endpoints of all vertical edges by x
then y. Within one x cancel repeated ordinates in pairs.
Crossing this x toggles precisely the vertical intervals
between the remaining pairs. Merge those toggles with
the old section by symmetric difference. A horizontal ray
through any cell crosses an even number of edges in a
closed walk, so the final section is empty. Every nonempty
toggle group changes the section. Each stored range is
visited a constant number of times across the sweep,
including work to test for coalescing. For n vertices and
r output rectangles the total is O(1+n log(1+n)+r) work
and O(1+n+r) storage.

For rectangles group the x events of the
[compressed coverage tree](blue1/rectangle_union.md).
Process all additions at one x, then all removals. A cell
first covered here is covered by a rectangle that starts
here and so does not end here. Removals therefore never undo
additions, and the section changes exactly when some update
changes the covered length. Only then read the new section.
Skip zero-length nodes and emit a whole covered node at once.
Otherwise visit both children from bottom to top. Multiplicity
makes each removal undo its matching insertion. For n rectangles
and r output tiles the tree uses O(1+n) space and O(1+n log(1+n))
update time. Reading k ranges visits O(1+k log(1+n)) nodes, and
each section read becomes k tiles of the result. The total is
O(1+(n+r) log(1+n)) worst-case work and O(1+n+r) storage.

## Measures and queries

| Operation | Contract | Worst-case cost |
|---|---|---|
| `area()` | Exact Int area, zero for empty | O(1) |
| `is_empty()` | True iff no occupied cell | O(1) |
| `perimeter()` | Exact UInt128 length including holes, zero for empty | O(1+r) |
| `rectangles()` | Independent list in left then bottom order, empty for empty | O(1+r) work and output |
| `contains_cell(x,y)` | Test the open unit cell above and right of the integer corner | O(log(2+r)) |
| `section(x)` | Independent `IntervalSet[Int]` of the k y intervals just right of x | O(log(2+r)+k) work, O(1+k) output |
| `locate(point)` | Return `PointLocation.inside`, `.outside` or `.boundary` | O(log(2+r)) |

Queries accept all integer coordinates. Outside the box
or for an empty set return false, an empty section or
outside as appropriate. Binary search first finds the
strip, then counts ordinates through y. An odd count
means filled. At a lattice point all four incident cells
must be filled for an interior point. A mix is boundary.

Sum the disjoint tile areas during construction. The box
bounds the total by 4×10¹⁸. Each y interval contributes two
horizontal edges of strip width and two vertical edges of
interval height. Subtract twice the common vertical length
on adjacent strips using an ordered intersection of their
sections. Each section participates at most twice. Perimeter
fits in 128 bits since each rectangle contributes at most
8×10⁹ and the tile count fits in an Int.

## Union

`a.union(b)` returns a new set with coverage in either
operand. Aliasing is safe and the empty set is an identity.
Sweep both strip streams in x order, inserting implicit empty
sections in gaps. On each common slab merge the two sorted
endpoint lists. Process equal y coordinates simultaneously
and emit an endpoint only when the union predicate changes.
This removes internal contacts and preserves alternation.

When one section is absent the result either vanishes or
copies the other section with its cached height. A single
continuous interval covering both extrema of another
section contains all its runs, including any gaps between
them. The only possible membership states inside that
interval are then the covering operand alone or both
operands. Evaluate the rule on those states at compile
time. If both are kept, copy the covering interval. If
only the overlap is kept, copy the covered section.
If neither is kept, emit nothing. Fall back to the full
merge for a complement inside the interval or partial
overlap. This also applies to the operations below.

For v endpoint visits in the common refinement, work is
O(1+v), at worst O((1+r)(1+s)). Each strip of one input can
be split at most twice per strip of the other. Scratch
takes O(1+r+s) and result space is linear in its own number
of tiles. Oversized results raise `storage_bounds`. The
pinned stdlib `Interval[Int]` gives a direct check on each
overlapping interval pair. Native [interval sets](interval-algebra.md)
provide an independent check for disconnected sections.

Run `pixi run test-orthogonal-union` and
`pixi run example-orthogonal-union` for the
[model checks](../tests/test_orthogonal_union.mojo)
and [courtyard example](../examples/orthogonal_union.mojo).

## E318 · Intersection and shared area

`a.intersection(b)` owns the positive-area intersection.
Use the union sweep with logical AND as its compile-time
rule. Equal endpoints are processed together, so strips
touching only on a side or corner give no coverage. An
empty operand yields empty. Ownership, aliasing, storage
checks and worst-case cost match union.

`a.intersects(b)` reports whether there is at least one
shared cell. `a.intersection_area(b)` returns the exact
Int area, zero when disjoint. Both accept aliases and
use O(1) scratch with no allocation or mutation. Walk the
two ordered strip streams, skipping all pairs without
positive common width. For each overlap advance through
the ordered y ranges in the same way. Whenever one interval
ends first, that interval cannot meet a subsequent one in
the other stream. A tied end consumes both intervals.
This visits each positive-area contribution once.
When one section has over eight times as many ranges, locate
each range of the shorter one in it by bisection and subtract
stored heights. So a pair of sections with p ≤ q ranges costs
O(p log(1+q)). One of the two strips ends with every pair, so
charge the pair to that strip. It pays for at most its own
ranges, once. For r and s tiles the total is
O(1+(r+s) log(2+r+s)) in the worst case. The area of an n by n
crossing grid takes O(n log n) to query while materializing n²
cells still takes Ω(n²) space and work. Stop at the first
positive height for the predicate.

Run `pixi run test-orthogonal-intersection` for the
[exhaustive masks and interval comparisons](../tests/test_orthogonal_intersection.mojo)
and `pixi run example-orthogonal-intersection` for the
[clipping example](../examples/orthogonal_intersection.mojo).

## E319 · Ordered difference and inclusion

`a.difference(b)` owns cells in a and absent from b.
The shared overlay uses the predicate A AND (NOT B).
Swapping operands can change the result. A set minus
itself is empty, subtracting empty returns an independent
copy, and empty minus any set stays empty. Inputs can
alias. The time, scratch and output bounds and storage
errors match union.

`a.difference_area(b)` equals area(a) minus the shared
area. These two disjoint pieces partition a, so the
subtraction is nonnegative. `a.is_subset(b)` checks whether
the remaining area is zero. Every nonempty remainder
has at least one unit cell. If area(a) ≥ area(b), only
identical sets can satisfy inclusion. Empty is a subset
of every set. Both queries leave both inputs unchanged
and take O(1+(r+s) log(2+r+s)) worst-case work and O(1) scratch.

Run `pixi run test-orthogonal-difference` and
`pixi run example-orthogonal-difference` for the
[partition checks](../tests/test_orthogonal_difference.mojo)
and [courtyard subtraction](../examples/orthogonal_difference.mojo).

## E320 · Symmetric difference

`a.symmetric_difference(b)` owns cells where the coverage
bits differ. Use the same parity merge as the ring sweep,
now on each shared slab. Equal operands cancel. Empty is
an identity. Both inputs are borrowed and may alias.
Complexity and storage errors match union.

`a.symmetric_difference_area(b)` returns the sum of the
two areas minus twice the shared area. This removes both
copies of every shared cell. Even the intermediate sum
fits in Int because it is at most 8×10¹⁸. Empty sets cause
no special cases. Use O(1+(r+s) log(2+r+s)) worst-case work
and O(1) scratch with no allocation or mutation.

Run `pixi run test-orthogonal-xor` for the
[parity and checkerboard checks](../tests/test_orthogonal_xor.mojo)
and `pixi run example-orthogonal-xor` for a
[room comparison](../examples/orthogonal_xor.mojo).
