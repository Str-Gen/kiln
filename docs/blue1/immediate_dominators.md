# D45 · Immediate dominators

[Example](../../examples/immediate_dominators.mojo) · [Native checks](../../tests/test_immediate_dominators.mojo)

`immediate_dominators(graph, entry)` borrows a stable DirectedGraph
and returns a new vertex-indexed List. A vertex dominates a reachable
target if every path from entry to the target contains that vertex.
The answer for a reachable non-entry vertex is its closest strict
dominator, the one dominated by every other strict dominator. The
entry points to itself. Unreachable vertices get −1. An invalid
entry, including any entry on an empty graph, raises. Loops, repeated
arcs and arcs from outside the reachable region are valid.

## Argument and review

Use the DFS tree of CLRS 4th ed., §20.3, and the balanced
link variant of [Lengauer and Tarjan, 1979](https://www.cs.princeton.edu/courses/archive/fall03/cs528/handouts/a%20fast%20algorithm%20for%20finding.pdf).
Number only reachable vertices in discovery order. D26 supplies
incoming rows. Work backwards through the tree. The semidominator
of w is the earliest start of a path ending at w with internal
vertices numbered above w. The DFS parent is always an eligible
start. The semidominator theorem reduces this minimum to immediate
earlier predecessors and the semidominators of later predecessors
and their ancestors numbered above w.

Only later vertices have been linked to their tree parents. Thus
each later predecessor's linked path excluding the current forest
root gives exactly the desired segment. A label minimizes the
semidominator over the segment skipped by its link. Combining two
consecutive links compares their two labels and preserves that
minimum. Unlinked vertices still hold their original number, with a
self-loop during its own scan contributing at most the current bound.
Unreachable predecessors stay −1 and are excluded before evaluation.

A plain link to the DFS parent can build deep trees. Instead keep
virtual trees. The subtrees of a current root form a chain ordered by
label. Linking w to its parent first merges subtrees of w that would
hide a smaller label of w, choosing the larger side as in the paper,
and then attaches the smaller of the two chains. An evaluation
compares the label of the virtual root too. That root can be the
current forest root r with its own number, which is harmless. The
vertex below r on the path has semidominator at most r, so r never
lowers the minimum, and a tie at r gives the same final answer.

File each w under its semidominator s. As soon as its path to s is
linked, take a vertex u minimizing the semidominator on that path,
excluding s. By the immediate dominator theorem, if the minimum is
s, return s for w. Otherwise w shares its immediate dominator with
u. Such a u strictly precedes w and lies below s, so the final
forward pass resolves all deferred pointers in one lookup each.
Siblings whose links come later enter a fresh bucket at the same s.

Storage follows the graph bounds and List allocation policy. The
result owns V integers. Scratch consists of the transpose including
arc positions, a constant number of V-slot arrays and bounded
iterative stacks. All graph borrows end at return. O(V+E) link and
evaluation calls on balanced virtual trees with path compression take
O(1+(V+E)α(V+E,V)) time in total for the inverse Ackermann function α,
including the linear traversal and reverse index.
A single evaluation can still take linear time.

The pinned stdlib supplies lists and bit operations. Verify the whole
tree two ways, by deleting every vertex before reachability and by
descending fixed-point intersection of predecessor sets. For each
non-root the dominators of its reported parent must be precisely
its strict dominators. Cover all digraphs through three vertices,
all loopless digraphs on four vertices and every entry (17,954
calls). Seed 4501 gives 257 additional graphs up to 15 vertices,
with reversed input order and doubled arcs. A chain of 65,537
reachable vertices tests a deep compression, an incoming arc
from outside the chain and mutation after snapshot. Chains, combs, binary
and random trees with extra arcs, up to 130 vertices, compare with
vertex deletion. See the [external replay](horizon.md#d45), timed with
the earlier simple links.
