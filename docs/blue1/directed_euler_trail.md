# D118 · Directed Euler trails

[Example](../../examples/directed_euler_trail.mojo) · [Native contracts](../../tests/test_directed_euler_trail.mojo)

Borrow a list of (source,destination) pairs. Return owned vertex
and input-edge sequences or None for infeasibility. Start and end
are independently optional, with −1 unrestricted. Reject other
out-of-range IDs and invalid storage dimensions. On zero arcs use
the required vertex if compatible, otherwise zero by default.
Different required endpoints are infeasible. A zero-vertex graph
admits the empty walk when both endpoints are unrestricted.
Copies take O(1+E) time and space.

For any trail each internal arrival pairs with a departure. Thus
out minus in must be all zero or have one +1 and one −1 fixing
the endpoints. In the balanced case choose a required endpoint
or the first edge's tail. Follow unused outgoing arcs in input
order with a per-row cursor. Degree balance forces the first
maximal walk to end at the selected target. Any residual walk
from a vertex of the trail closes at its starting point. Popping
a vertex and its incoming ID only after exhausting its row and
then reversing the lists splices these closed walks into place.
A shorter result means some arc was unreachable from the chosen
start, so no complete trail exists. Loops and parallel IDs each
advance their own slot exactly once.

Total time and space O(1+V+E). Peak logical storage includes
E row entries, two V-entry scalar arrays, V row headers, at
most E+1 stacked vertices and E incoming IDs and the same bounds
for output. No recursion. Tests enumerate every arc ordering
of length zero through four over three vertices, checking all
16 endpoint choices by permutation search, plus 65,537 loops.
[Native measurements](horizon.md#d118).
