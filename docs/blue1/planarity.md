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

For a negative decision, keep at most 3V−5 simple edges, which Euler's
bound shows to be enough. The rest runs in [a separate private module](../../src/datastructures/_kuratowski.mojo)
in three linear steps.

**Find a critical subtree.** Number the DFS forest in preorder and add
return edges by descending upper endpoint v, following the edge addition
method of Boyer and Myrvold, *On the Cutting Edge: Simplified O(n)
Planarity by Edge Addition* (2004). Only the outer cycle of each
biconnected part is stored, because the left-right solver supplies any
embedding needed later. The first v with an edge that does not fit names
a child c. Let H be the graph induced by the subtree of c, and let r be
all proper ancestors of v contracted to one vertex. Then H with v, r
and the edge vr is nonplanar. The steps below v succeeded, so it becomes
planar once v and r are contracted to a single vertex s.

**Reduce it to a few paths.** Embed H+s and delete s. All neighbors of s
then lie on one face of H, whose boundary contains one outer cycle for
each biconnected part. Mark every vertex of H by its edges to v and to
r. For a part B, a vertex of its cycle also takes the marks of everything
attached to it outside B. At least one of these cases holds:

* Some vertex x has three branches in H−x that each reach v and r.
  Contracting the branches gives K₃,₃ with sides {x, v, r} and the
  three branches.
* Some cycle has four distinct vertices marked v, r, v, r in cyclic
  order. With v, r and vr they give K₃,₃.
* Some cycle has three vertices marked both v and r. With v, r and vr
  they give K₅.

Otherwise every cycle splits into an arc for v and an arc for r, meeting
at the vertices marked both. At most two branches with both marks meet
at any vertex, so these branches form a chain. The arcs of consecutive
parts line up, the remaining branches fit beside them, and v and r can
be placed on the two sides. That would embed the nonplanar graph.

Keep the cycle, or the paths inside the three branches, one path for
each mark used, and the tree path from v to the highest ancestor used.
Every path follows tree edges, except that a branch through the parent
of x is searched without x so that its two paths meet before x.

**Finish.** Strip leaves and suppress degree-two vertices. The kept graph
has at most six independent cycles, hence at most 15 suppressed paths.
Test each path once and drop it if the rest stays nonplanar. What remains
is edge-minimal and nonplanar, so it is a subdivision of K₅ or K₃,₃ by
Kuratowski's theorem. It is minimal by inclusion, not by edge count. The
result is deterministic for a given input order.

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

All inputs take O(1+V+E) worst-case time and space, and so does each
standalone checker. The planar case uses the left-right passes above.
For a negative result, edge addition looks for the root of an outer cycle
in both directions at once. Of every two vertices it visits, one is
covered when the edge goes in, apart from a constant number for each
return edge or merged part. The step that fails visits each vertex a
constant number of times. Covered vertices and vertices with no use left
are unlinked from their cycle for good, so later walks never see them
again. Children are ordered once by bucketed lowpoints. The embedding of
H+s, the boundary walk, the marks and the paths are single linear passes.
The final probes run on graphs of constant size.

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
obstruction IDs. Compare edge addition with the left-right verdict on
20,000 graphs with seven or eight vertices, 4,000 subdivisions of K₅ and
K₃,₃ with planar clutter, loops, parallel edges and extra components,
10,000 chains of planar parts closed by up to four edges, and Möbius
ladders with up to 16,384 vertices. Check there that at most 15 paths
reach the final step. The [external replay](horizon.md#d47) timings
describe the earlier quadratic extraction.
