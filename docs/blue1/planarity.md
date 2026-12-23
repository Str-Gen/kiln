# D47 · Certified planarity

[Example](../../examples/planarity.mojo) · [Native checks](../../tests/test_planarity.mojo)

`planarity(n, edges)` borrows an undirected multigraph, retaining
original edge positions. It returns an owned `PlanarityResult`.

- If `is_planar`, `rotation[v]` gives a cyclic order of all darts
  leaving v. Dart 2i leaves the supplied u endpoint of edge i, dart
  2i+1 leaves v. Both are present even for a loop. A vertex with
  no incidences has an empty row. The obstruction is empty.
- Otherwise the rotation is empty and `obstruction` lists distinct
  input edge IDs forming a subdivision of K₅ or K₃,₃. Other input
  edges between those vertices are immaterial.

The empty graph is planar. Disconnected components have independent
sphere embeddings. Invalid counts or endpoints raise. The predicates
`is_planar_rotation` and `is_kuratowski_subdivision` check a candidate
for the supplied graph in linear time. Malformed witness data gives
false. Keep input order and endpoint directions when interpreting
a snapshot. Neither coordinates nor an outer face are prescribed.

## Construction

The baseline uses explicit DFS frames (CLRS 4th ed., §20.3) and
the [left-right criterion and embedding order of Brandes](https://acm.math.spbu.ru/~sk1/courses/1819s_au3/conspect/papers/brandes2010-planarity.pdf),
§§4–5. See [the private solver](../../src/datastructures/_left_right.mojo).
Use the smaller endpoint to gather all parallel copies into one
bundle with input IDs. Discard loops temporarily. These reductions
preserve planarity in both directions. A single edge expands to a
strip with opposite orders at its ends, and consecutive darts at
one endpoint can insert a loop in a small disk. Both constructions
respect the cyclic order of all other darts.

A depth-first forest directs every simple edge toward either a
new child or a proper ancestor. On retreat, merge the two lowest
distinct reachable return heights with the parent's pair, capped
at its tail depth. Bucket order by twice the lowest height, adding
one when a second distinct return lies strictly above the tail.
This puts the lowest returns first and resolves ties between
branches with and without a chord.

A second DFS maintains ordered pairs of intervals of return edges.
One interval must lie on a common side and the paired interval
on its opposite. A pair can still flip as a whole. Each tree edge
saves the stack height before entering its subtree. The first
branch supplies the lowest representative. For subsequent branches
align returns at that height, put higher returns together, then
merge earlier intervals whose deepest return conflicts across the
fork on the other side. Two nonempty opposing intervals forced
onto the same side, or two sides both conflicting with the new
branch, give a contradiction. When retreating, discard returns
ending at the parent, retaining relative signs. The stack order
restricts partial trimming to the top remaining pair.

The left-right criterion gives sufficiency of consistent constraints.
Fold relative signs along the reference forest and order the outgoing
darts by signed nesting depth. Prepend the incoming tree dart.
In a third DFS splice each incoming back dart at the left or right
boundary of the corresponding active child in its ancestor's row.
Use circular links, so insertion takes constant time even at a hub.
Finally expand the bundles. A malformed internal certificate raises
instead of reporting a verdict.

## Extracting a subdivision

For a negative decision, strip leaves and isolated components and
suppress maximal degree-two paths in the simple graph. Keep one
path between each pair of distinct branch vertices. Reversing
these operations only attaches trees, adds parallel edges or loops,
subdivides edges or adds separate cycles. Thus the reduced graph
is still nonplanar. For B remaining branch vertices, retain at
most 3B−5 edges. Euler's bound guarantees any prefix that long
already certifies nonplanarity.

Maintain a nonplanar union of a prefix and a list of essential
edges. Probe removing a suffix of the prefix. Keep the deletion
if the remaining graph is nonplanar, then try twice as many.
If deletion would restore planarity, halve the batch. At one edge
such a failure proves the edge necessary in every remaining
nonplanar subgraph. Move it to the essential list. At termination
the remaining graph is edge-minimal nonplanar. By Kuratowski's
theorem it consists of a subdivision of K₅ or K₃,₃ and possibly
isolates. Expand its edge-disjoint paths back to the original IDs.
This minimizes by inclusion. It does not minimize the edge count
across all possible witnesses.

## Checks and bounds

For the positive certificate, verify each dart occurs once at the
right vertex. Following the twin and then the cyclic successor
permutes the darts. Its cycles bound disks in the oriented surface
formed by thickening vertices and edges and capping the boundary.
Count a separate face for each isolate. Euler characteristic at
most two per component, with equality only at genus zero, allows
a single check V−E+F=2C. D48 uses the same permutation.

For the negative certificate, check distinct IDs and exactly five
degree-four or six degree-three branch vertices. All other used
vertices must have degree two. Consume entire paths once, rejecting
self-connections, repeated pairs or leftover edges. Five vertices
then force a complete graph. In the cubic case require the three
neighbors of one vertex to be independent. Their nine incident
edges force the complete bipartite graph. Branch masks use at
most six bits.

Use O(1+V+E) storage including results and scratch. Each traversal
is linear. Each return edge enters once, each merge removing
multiple pairs reduces the stack size, trimming removes each edge
once, and each relative link is resolved once. The counted order
uses keys in ±(2 min(V,E)+1). Under B21's vertex and edge bounds
the largest bucket count, 4E+3 Int slots, fits, as do the four-Int
conflict records and both darts of every edge. Follow List
allocation behavior. No input borrow escapes. All paths are
iterative. The branches and data-dependent links use scalar code.

Planar inputs take O(1+V+E) worst-case time. Each standalone checker
also takes linear time and scratch. Negative extraction takes
O(1+V+E+B²) worst-case time. Each probe costs O(B), successful
deletions and singleton decisions reduce the prefix, and successive
halvings are bounded in total by the preceding doublings. This
trades additional decision calls for a simple original-edge
certificate. Large nonplanar graphs with many branch vertices
can be substantially more expensive than the initial decision.

## Validation

Check all 33,868 labelled simple graphs through six vertices by
enumerating complete and complete bipartite subgraphs and the
only possible extra subdivision, one extra vertex in K₅. Check
minimality after every selected edge deletion. Independently
count faces by walking the mirror order with a Set. Seed 4701
gives 96 stacked triangulations with shuffled edges, also expanded
with parallel arcs, loops, an isolate and a separate component.
Seed 4702 gives 1,536 sparse multigraphs and their reflected labels
and reversed inputs. Suppress witness vertices in an independent
bit matrix. Check both obstructions with 0, 1, 9 and 4,096 inserted
vertices per edge and pendant noise. Delete one essential edge
and require a valid embedding. Also cover a 65,537-cycle, malformed
darts, a positive-genus rotation, invalid inputs and extraneous
obstruction IDs. See the [external replay](horizon.md#d47).
