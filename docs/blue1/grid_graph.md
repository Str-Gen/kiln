# D106 · Implicit rectangular grid

[Example](../../examples/grid_graph.mojo) · [Native contracts](../../tests/test_grid_graph.mojo)

`GridGraph(rows, columns, wrap_rows=False, wrap_columns=False)`
owns only its dimensions and flags. Require nonnegative dimensions
and a product within the [graph vertex limit](../graph-storage.md).
Any zero axis gives an empty graph. A division check guards the
product before multiplication. All access, construction, copies
and storage take O(1). There is no adjacency allocation or view.

* `vertex_count()` counts cells. `vertex(row,column)` returns
  row·columns + column. `coordinates(v)` inverts this with
  quotient and remainder after validation, including a check
  before any division on an empty grid. Input coordinates never wrap.
* `out_degree(v)` counts distinct other cells one step away.
  `neighbor_at(v,i)` indexes those neighbors from zero. Invalid
  IDs, coordinates or neighbor indices raise.

Process row changes before column changes, negative direction
before positive. A unit axis contributes no edge. A length-two
axis contributes one, because the two wrapped directions would
coincide. On larger axes retain both wrapped directions or only
in-range steps. Changes on different axes cannot collide. This
gives at most four distinct neighbors. Existing DirectedGraph
traversals therefore apply directly.

Tests build explicit adjacency by pairwise wrapped coordinate
distances for all dimensions zero through four and all wrap
flags. Compare every BFS source, degrees, duplicate suppression,
order, invalid inputs and large implicit counts. The pinned
stdlib Set checks uniqueness. See [comparison](horizon.md#d106).
