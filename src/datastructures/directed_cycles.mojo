"""Enumerate simple directed cycles. See docs/blue1/directed_cycles.md."""
from .graph import AdjacencyListGraph, DirectedGraph, _MAX_VERTICES, _MAX_EDGES
from .strongly_connected_components import strongly_connected_components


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
](graph: G) raises -> Tuple[AdjacencyListGraph, List[Int]]:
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
    return rows^, last^


def _can_close(
    g: AdjacencyListGraph,
    root: Int,
    start: Int,
    active: List[Bool],
    mut seen: List[Bool],
    mut queue: List[Int],
    mut steps: Int,
    limit: Int,
) raises -> Optional[Bool]:
    # Reachability excluding the path except its first vertex. Reset
    # only touched marks on the next call. None means interrupted.
    for u in queue:
        seen[u] = False
    queue.clear()
    queue.append(start)
    seen[start] = True
    var head = 0
    while head < len(queue):
        var u = queue[head]
        head += 1
        for v in g.neighbors(u):
            if steps == limit:
                return None
            steps += 1
            if v == root:
                return True
            if v > root and not active[v] and not seen[v]:
                seen[v] = True
                queue.append(v)
    return False


def directed_cycles[
    G: DirectedGraph
](
    graph: G, visit: Some[def(List[Int]) -> Bool], *, max_steps: Int
) raises -> CycleSearchResult:
    """Visit each simple directed cycle at its least ID. Collapse repeated arcs.

    Borrow stable dense graph. Visitor borrows the path without closing
    repetition, including singletons for loops. False cancels immediately.
    Reject invalid sizes, IDs and negative budgets. Empty completes.
    O(1+V+E+steps) time plus callbacks, O(1+V+E) space. A step is one
    search or reachability arc inspection after linear preprocessing.
    """
    comptime Result = CycleSearchResult
    comptime Status = CycleSearchStatus
    if max_steps < 0:
        raise Error("negative cycle search budget")
    var g, last = _cyclic_rows(graph)
    var n = g.vertex_count()
    var path = List[Int](capacity=n)
    var index = List[Int](length=n, fill=0)
    var active = List[Bool](length=n, fill=False)
    var seen = List[Bool](length=n, fill=False)
    var queue = List[Int](capacity=n)
    var steps = 0
    var reported = 0
    for root in range(n):
        if last[root] < root:
            continue
        path.append(root)
        active[root] = True
        while path:
            var u = path[len(path) - 1]
            var degree = g.out_degree(u)
            if index[u] == degree:
                index[u] = 0
                active[u] = False
                _ = path.pop()
                continue
            if steps == max_steps:
                return Result(Status.exhausted, steps, reported)
            steps += 1
            var v = g.neighbor_at(u, index[u])
            index[u] += 1
            if v == root:
                reported += 1
                if not visit(path):
                    return Result(Status.cancelled, steps, reported)
            elif v > root and not active[v]:
                # Test for a return before exploring a branch. A forced
                # chain can be traversed directly without repeated probes.
                if degree > 1:
                    var possible = _can_close(
                        g, root, v, active, seen, queue, steps, max_steps
                    )
                    if not possible:
                        return Result(Status.exhausted, steps, reported)
                    if not possible.value():
                        continue
                path.append(v)
                active[v] = True
    return Result(Status.complete, steps, reported)
