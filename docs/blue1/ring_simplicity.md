# D53 · Simple rings

[Example](../../examples/ring_simplicity.mojo) · [Native contracts](../../tests/test_ring_simplicity.mojo)

`ring_simplicity(ring)` borrows a List of [IntPoint](convex_hull.md)
in either winding. Reject any coordinate outside ±10⁹ before deciding.
Drop exactly one optional copy of the first vertex from the end
when it is present and the List has at least two elements.
Let n be the remaining length. Edge i starts at vertex i and
ends at vertex (i+1) modulo n. Edges include both endpoints.

The returned RingSimplicity owns three scalars. A simple ring
has at least three vertices, no zero-length edges, and each
pair of closed edges intersects only at its required common
endpoint if adjacent, or nowhere otherwise. This permits straight
continuations. The `simple` flag is true exactly then.

* When simple, `first_edge` and `second_edge` are both −1.
  The same indices with a false flag mean fewer than three
  vertices, including empty input.
* Equal nonnegative indices give the first zero-length edge.
  That check takes precedence over pairs.
* Otherwise return the lexicographically first conflicting pair
  with the lower index first. This includes adjacent backtracking,
  shared nonadjacent endpoints, overlaps and proper crossings.

Scalar target O(n²+1) worst-case time, O(1) scratch. No borrowed
state survives the call. The pinned stdlib supplies List but no
ring simplicity predicate.

## Argument and review

The closing edge follows the same rule as every other edge.
A separate linear pass detects zero-length edges. Scan each
remaining unordered pair in increasing (i,j) order and apply
[the B27 predicate](segment_intersection.md). Consecutive
edges necessarily meet at their joint. An intersection of
two distinct points or more is a positive-length overlap,
so exactly a one-point hit is legal for these pairs. This also
covers edges zero and n−1. For every other pair require no hit.
All scalar products and rational hits satisfy B27's bounds.
An accepted ring needs n(n−1)/2 constant-work predicates. The
implementation never forms this product. All indices plus one
fit because a List of IntPoint must fit in memory.

Native tests enumerate all 66,430 walks through five vertices on
the 3×3 grid, including short and multiply closed inputs. The
model enumerates parameters with denominators through eight.
Two nonparallel grid directions give determinant at most eight
in magnitude, and any collinear overlap includes a grid
endpoint. Thus the model can find every conflict independently,
including the exact first witness. Further cases place a crossing
at extreme coordinates, backtrack across the closure and scan a
1,027-vertex rectangle with a collinear chain in both directions.
A late bad coordinate raises even after a visible defect.

See [comparison](horizon.md#d53).
