# D46 · A bounded search for a graph isomorphism

[Example](../../examples/graph_isomorphism.mojo) · [Native checks](../../tests/test_graph_isomorphism.mojo)

`graph_isomorphism(a, b, max_trials=k)` compares stable directed
multigraphs, including loops, parallel arcs and isolated vertices.
A match must preserve every ordered pair's multiplicity. Represent
an undirected edge by two opposite arcs. The two storage types may
differ. A negative limit raises.

The owned `IsomorphismResult` contains a status, a List and a trial
count. For `IsomorphismStatus.isomorphic`, `mapping[u]` is the
image of u in b. The empty graphs match with an empty mapping.
`different` certifies that no such bijection exists. `exhausted`
means that another trial was needed to continue. Both return an
empty List. A budget may run out exactly on a proof or a match,
which takes priority over exhaustion. Shape checks and preparation
consume no trials.

## Argument and review

Use BFS (CLRS 4th ed., §20.2) over the weak components of a.
Visit roots in ascending ID order and otherwise use first discovery
over outgoing then incoming neighbors. Construct one reverse graph
per input using D26. Build neighbor rows ignoring loops, direction
and repeats for the traversal only. A bijection must preserve each
vertex's outdegree, indegree and loop count, so compare sorted
multisets of those triples first using the pinned stable merge sort.

At depth j the two assignment arrays are mutual inverses between
the first j vertices and a subset of b. All arc multiplicities inside
this partial bijection agree. For a component root, enumerate all
unassigned vertices via a doubly linked list with a sentinel. Save
each removed vertex's two links. Undo in reverse order so its exact
neighbors are present again. For a nonroot, try every distinct weak
neighbor of its parent's assigned image. A true bijection must use
one. One trial inspects one candidate, including a used neighbor or
a degree mismatch. Equality of loop counts covers the diagonal.

For each direction, count arcs from the new vertex to assigned
images and consume the counts on the other side. Reject excesses
even if all counts have already reached zero. After a shortfall or
an early conflict clear any unconsumed cells by rescanning the first
row. Thus comparisons use fresh counts and only incident arcs.
Every extension preserves the invariant. A complete assignment
certifies a bijection. Each failure resumes at the next candidate
of the previous depth, so exhaustion of the root list proves absence.
The explicit cursors, counts and restoration links avoid recursion
or a matrix. Check the budget before incrementing even at Int.max.

For V vertices, M total arcs and maximum incident degree Δ,
preprocessing takes O(1+M+V log(V+1)) worst-case time. Each trial
checks at most O(1+Δ) entries, and all backtracking is charged to
prior accepted trials. Search can be factorial on symmetric inputs.
The limit controls trials, excluding preprocessing. Space is O(V+M+1)
including the independent result of up to V integers. Follow
GraphTranspose sizes and List allocation behavior. Reject invalid
vertex counts before comparing shapes. Require stable DirectedGraph
access throughout. The result retains no views.

Verify all 262,405 ordered pairs of digraphs through three vertices
with loops against every needed permutation of dense count matrices.
Check bijectivity with a Set. Seed 4601 adds 160 multigraphs, each
relabelled and with one arc reversed in a second check. Sweep every
trial limit through completion for regular graphs, unequal component
sizes, equal degree sequences with different multiplicities, empty
graphs and isolates. Test 32,769 isolated vertices and a reversed
chain that deep. See the [external replay](horizon.md#d46).
