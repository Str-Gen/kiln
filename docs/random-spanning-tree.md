# F208 · Sampling an undirected spanning tree

[Example](../examples/random_spanning_tree.mojo) ·
[Tests](../tests/test_random_spanning_tree.mojo)

`random_spanning_tree(n, edges, root, engine, max_words=k)` borrows a
nonempty connected undirected multigraph and advances a caller-owned
`RandomWordEngine` by at most k calls. Alternatively, pass a borrowed
span of UInt64 words as the fourth argument. Its length is the budget.
Return an owned `SampledTree` with `parent[v]`, the original edge ID in
`parent_edge[v]` and the total `words_used`. The root is its own parent
and has edge ID −1. A singleton consumes zero words.

## Word protocol and failure

`SpanningTreeError` distinguishes a negative budget, invalid graph
size or endpoints, invalid root, disconnected graph, out-of-range word
and an exhausted budget. Validation finishes before any draw. Exhaustion
reports the consumed count. A bad word reports its zero-based position
and is consumed. There is no partial tree and no rewind. Keep a copy of
the original engine or supply a longer prefix to replay. A source must
produce each word in finite time, and its inclusive compile-time interval
must contain at least two words.

Walk from uncommitted vertices in increasing ID order, stopping on first
contact with the tree. Choose uniformly among **incidences** in input
order. A loop occurs twice and parallel edges keep separate identities.
A single choice consumes no word. For degree d > 1 and source alphabet
size B, use the least k with Bᵏ ≥ d. Read k base-B digits most significant
first, subtracting `min_word`. Divide the result by floor(Bᵏ/d), retrying
if the quotient is d or greater. Each accepted index has the same number
of preimages. Rejections count against the same budget as all walks.
Bᵏ < dB fits in UInt128. The full-width span uses B = 2⁶⁴.

## Correctness and cost

This is Wilson's loop-erased random walk. Overwriting a vertex's exit
on each visit erases cycles implicitly. Following the final exits from
the start encounters strictly increasing last-departure times until
the old tree. Commit just this simple path. Induction gives one rooted
tree with a valid edge for every nonroot vertex. Earlier uncommitted
exits are ignored until overwritten. With independent uniform words
and no truncation Wilson's law is uniform over edge-distinct spanning
trees. Conditioning on finishing within a budget can bias that law.
A deterministic stream promises reproducibility only.

Graph validation and incidence construction follow CLRS, fourth
edition §20.3. See chapter 5 for randomized analysis. For W consumed
words, use O(1 + V + E + W) work with constant-cost source draws and
O(1 + V + E) storage including output. A forced step at a leaf either
hits the tree or reaches a vertex with at least two choices. At most
one final path edge per nonroot is committed. A small alphabet may
require several digits per step, all charged to W or the final failed
attempt. Scalar choices depend on earlier draws. The pinned standard
library's global random integer API has no matching replay or budget
contract. Kiln's unbounded `random_bits` can retry internally and would
hide word consumption from this budget.
