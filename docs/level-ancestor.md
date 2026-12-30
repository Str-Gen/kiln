# Level ancestors

[Example](../examples/level_ancestor.mojo) · [Tests](../tests/test_level_ancestor.mojo)

`LevelAncestor(parents)` snapshots a parent List or immutable Span. Use −1
for roots. Invalid parents, cycles and unrepresentable buffers raise. The empty
forest is valid.

* `ancestor(v, k)` returns the vertex k edges above v. Zero gives v. It returns
  None beyond the root and raises for negative k.
* `ancestor_at_depth(v, d)` returns the ancestor of v at depth d, counted from
  its root. It returns None below v and raises for negative d.
* `depth(v)` counts edges to the root and `len` counts vertices.

Invalid vertices always raise. The results and errors of `ancestor` match
[BinaryLiftingLCA](tree-queries.md), which needs O(n log(n+1)) space and
O(log(n+1)) time per query but also finds common ancestors.

## Construction

Number the vertices in the preorder of [RootedForest](tree-queries.md). The
ancestor of i at depth d is the last entry up to i with depth d, because depth
grows by at most one per entry and any later root or sibling subtree would
bring a smaller or equal depth.

**Blocks.** Split the preorder into blocks of 64. For each entry keep a word
that marks its ancestors in the same block, and itself. These are the entries
above everything after them, kept by a stack that pushes and pops each entry at
most once. The marked entries have consecutive depths. If the target is among
them, find it by its rank in the word with six halvings.

**Ladders.** Otherwise the target lies before the block. It is then also an
ancestor of the block's first entry s. Continue each vertex into a child of
greatest height to split the forest into long paths. Store each path of h
vertices after the h ancestors above its top, or all of them if there are
fewer. All ladders have at most 2n entries. A vertex with height at least j
lies on a long path with at least j+1 vertices, so its ladder reaches its
ancestor j levels up.

**Jumps.** Only for the first entry of each block, store the ancestors at the
distances 1, 2, 4 and so on. To go up r levels from s, take the largest power
of two that is at most r. The jump ends at a vertex with at least that height,
and less than the same distance remains. One ladder entry finishes the query.
Each jump entry is itself one ladder step from the previous one.

There are at most n/64 + 1 blocks with at most 63 jumps each, and no more than
the bit width of the greatest depth, so the jumps take O(n+1) space.

| Operation | Worst-case time | Storage |
|---|---|---|
| Build / copy | O(n+1) | O(n+1) |
| `ancestor`, `ancestor_at_depth`, `depth`, `len` | O(1) | O(1) |

Tests compare every distance of every vertex with parent walks on all forests
of up to six vertices in two labelings, and on eight shapes with sizes around
the block length and shuffled labels. They also cover a chain of 40,000
vertices with branches.

Run `pixi run test-level-ancestor` and `pixi run example-level-ancestor`.
