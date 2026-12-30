"""Johnson's simple directed cycles. See docs/blue1/directed_cycles.md."""
from .graph import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    _MAX_VERTICES,
    _MAX_EDGES,
)
from .strongly_connected_components import (
    SCCResult,
    strongly_connected_components,
)


enum CycleSearchStatus(Equatable, ImplicitlyCopyable, Writable):
    """Only complete proves that every cycle was reported."""

    case complete
    case cancelled
    case exhausted

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct CycleSearchResult(ImplicitlyCopyable):
    """Arc inspections after preprocessing and visitor calls. O(1) copy."""

    var status: CycleSearchStatus
    var steps: Int
    var reported: Int


def _cyclic_rows[
    G: DirectedGraph
](graph: G) raises -> Tuple[CSRGraph, List[Int], _Components]:
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid cycle search vertex count")
    var simple = AdjacencyListGraph(n)
    var seen = List[Int](length=n, fill=-1)
    var total = 0
    for u in range(n):
        var degree = graph.out_degree(u)
        if degree < 0 or degree > _MAX_EDGES - total:
            raise Error("invalid cycle search edge count")
        total += degree
        for i in range(degree):
            var v = graph.neighbor_at(u, i)
            if v < 0 or v >= n:
                raise Error("invalid cycle search endpoint")
            if seen[v] != u:
                simple.add_edge(u, v)
                seen[v] = u

    var partition = strongly_connected_components(simple)
    var rows = AdjacencyListGraph(n)
    var last = List[Int](length=n, fill=-1)
    for u in range(n):
        for v in simple.neighbors(u):
            if partition.component_ids[u] == partition.component_ids[v]:
                rows.add_edge(u, v)
                last[v] = u
    return rows.to_csr(), last^, _Components(partition)


def _has_loop(g: CSRGraph, vertex: Int) -> Bool:
    for arc in range(g._offsets[vertex], g._offsets[vertex + 1]):
        if g._destinations[arc] == vertex:
            return True
    return False


struct _Components(Movable):
    """Strong components of the vertices from the current root upward.

    A component is a range of _order, identified by its first position.
    Finishing a root leaves its component stale until refined.
    """

    var _order: List[Int]
    var _of: List[Int]
    var _end: List[Int]
    var _stale: List[Bool]
    # Discovery number, zero before discovery and -1 once assigned.
    var _number: List[Int]
    var _low: List[Int]

    def __init__(out self, partition: SCCResult):
        var n = len(partition.component_ids)
        self._order = List[Int](capacity=n)
        self._of = List[Int](length=n, fill=0)
        self._end = List[Int](length=n, fill=0)
        self._stale = List[Bool](length=n, fill=False)
        self._number = List[Int](length=n, fill=0)
        self._low = List[Int](length=n, fill=0)
        for members in partition.components:
            var start = len(self._order)
            for v in members:
                self._order.append(v)
                self._of[v] = start
            self._end[start] = len(self._order)

    def size(self, vertex: Int) -> Int:
        var start = self._of[vertex]
        return self._end[start] - start

    def refine(
        mut self,
        g: CSRGraph,
        root: Int,
        mut cursor: List[Int],
        mut steps: Int,
        limit: Int,
    ) -> Bool:
        # Tarjan's algorithm on the members not below root, charging every
        # arc. False means interrupted. All cursors start and end at zero.
        var old = self._of[root]
        var members = List[Int]()
        for i in range(old, self._end[old]):
            var v = self._order[i]
            if v >= root:
                members.append(v)
                self._number[v] = 0
            else:
                # A new component may reuse the old ID.
                self._of[v] = -1
        var start = old
        var time = 0
        var path = List[Int]()
        var pending = List[Int]()
        for first in members:
            if self._number[first]:
                continue
            path.append(first)
            while path:
                var u = path[len(path) - 1]
                if self._number[u] == 0:
                    time += 1
                    self._number[u] = time
                    self._low[u] = time
                    pending.append(u)
                var arc = g._offsets[u] + cursor[u]
                if arc < g._offsets[u + 1]:
                    if steps == limit:
                        return False
                    steps += 1
                    cursor[u] += 1
                    var v = g._destinations[arc]
                    # A new component may reuse the old ID. Its members
                    # already have number -1.
                    if v < root or self._of[v] != old:
                        continue
                    if self._number[v] == 0:
                        path.append(v)
                    elif self._number[v] > 0:
                        self._low[u] = min(self._low[u], self._number[v])
                    continue
                cursor[u] = 0
                _ = path.pop()
                if path:
                    var parent = path[len(path) - 1]
                    self._low[parent] = min(self._low[parent], self._low[u])
                if self._low[u] < self._number[u]:
                    continue
                var next = start
                while True:
                    var v = pending.pop()
                    self._order[next] = v
                    self._of[v] = start
                    self._number[v] = -1
                    next += 1
                    if v == u:
                        break
                self._end[start] = next
                self._stale[start] = False
                start = next
        return True


struct _Blocks(Movable):
    """Vertices that cannot return to the root before another is released.

    Waiting arcs form one list per destination. An arc is in at most one.
    """

    comptime _ABSENT = -2
    var _blocked: List[Bool]
    var _head: List[Int]
    var _next: List[Int]
    var _sources: List[Int]
    var _work: List[Int]

    def __init__(out self, g: CSRGraph):
        var n = g.vertex_count()
        self._blocked = List[Bool](length=n, fill=False)
        self._head = List[Int](length=n, fill=-1)
        self._next = List[Int](length=g.edge_count(), fill=Self._ABSENT)
        self._sources = List[Int](length=g.edge_count(), fill=0)
        self._work = List[Int]()
        for u in range(n):
            for arc in range(g._offsets[u], g._offsets[u + 1]):
                self._sources[arc] = u

    def wait(mut self, arc: Int, destination: Int):
        if self._next[arc] == Self._ABSENT:
            self._next[arc] = self._head[destination]
            self._head[destination] = arc

    def clear(mut self, vertex: Int):
        self._blocked[vertex] = False
        var arc = self._head[vertex]
        self._head[vertex] = -1
        while arc != -1:
            var next = self._next[arc]
            self._next[arc] = Self._ABSENT
            arc = next

    def release(mut self, vertex: Int):
        # Follow waiting arcs backwards from a vertex that lies on a cycle.
        self._blocked[vertex] = False
        self._work.append(vertex)
        while self._work:
            var v = self._work.pop()
            var arc = self._head[v]
            self._head[v] = -1
            while arc != -1:
                var next = self._next[arc]
                self._next[arc] = Self._ABSENT
                var u = self._sources[arc]
                if self._blocked[u]:
                    self._blocked[u] = False
                    self._work.append(u)
                arc = next


def directed_cycles[
    G: DirectedGraph
](
    graph: G, visit: Some[def(List[Int]) -> Bool], *, max_steps: Int
) raises -> CycleSearchResult:
    """Visit each simple directed cycle at its least ID. Collapse repeated arcs.

    Borrow stable dense graph. Visitor borrows the path without closing
    repetition, including singletons for loops. False cancels immediately.
    Reject invalid sizes, IDs and negative budgets. Empty completes.
    O(1+(V+E)(C+1)) time for C cycles plus callbacks, O(1+V+E) space. Also
    O(1+V+E+steps) under any budget. A step is one arc inspection by the
    path search or a component refinement, after linear preprocessing.
    """
    comptime Result = CycleSearchResult
    comptime Status = CycleSearchStatus
    if max_steps < 0:
        raise Error("negative cycle search budget")
    var g, last, parts = _cyclic_rows(graph)
    var n = g.vertex_count()
    var path = List[Int](capacity=n)
    var index = List[Int](length=n, fill=0)
    var found = List[Bool](length=n, fill=False)
    var blocks = _Blocks(g)
    var steps = 0
    var reported = 0
    for root in range(n):
        # A cycle with this minimum needs an arc from the root or above.
        if last[root] < root:
            continue
        if parts._stale[parts._of[root]]:
            if not parts.refine(g, root, index, steps, max_steps):
                return Result(Status.exhausted, steps, reported)
            if parts.size(root) == 1 and not _has_loop(g, root):
                continue
        # The root is the least vertex of a cyclic component, so at least
        # one report pays for this search and the next refinement.
        var component = parts._of[root]
        for i in range(component, parts._end[component]):
            blocks.clear(parts._order[i])
        path.append(root)
        blocks._blocked[root] = True
        found[root] = False
        while path:
            var u = path[len(path) - 1]
            var arc = g._offsets[u] + index[u]
            if arc < g._offsets[u + 1]:
                if steps == max_steps:
                    return Result(Status.exhausted, steps, reported)
                steps += 1
                index[u] += 1
                var v = g._destinations[arc]
                if v == root:
                    found[u] = True
                    reported += 1
                    if not visit(path):
                        return Result(Status.cancelled, steps, reported)
                elif parts._of[v] == component and not blocks._blocked[v]:
                    path.append(v)
                    blocks._blocked[v] = True
                    found[v] = False
                continue
            index[u] = 0
            _ = path.pop()
            if found[u]:
                blocks.release(u)
                if path:
                    found[path[len(path) - 1]] = True
                continue
            # Every way back meets the path. Wait for a successor.
            for arc in range(g._offsets[u], g._offsets[u + 1]):
                var v = g._destinations[arc]
                if parts._of[v] == component:
                    blocks.wait(arc, v)
        parts._stale[component] = True
    return Result(Status.complete, steps, reported)
