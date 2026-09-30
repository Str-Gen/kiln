"""Checked Int64 shortest paths and spanning forests; CLRS fourth edition 21–22.

See docs/weighted-graph-algorithms.md for invariants and arithmetic contracts.
"""

from std.sys import size_of
from .disjoint_set import DisjointSet
from .indexed_priority_queue import IndexedPriorityQueue, PriorityEntry
from .priority_queue import PriorityQueue


@fieldwise_init
struct WeightedEdge(Copyable, Movable):
    """Scalar edge record (source, destination, Int64 weight); O(1) copy/move.

    Functions validate endpoints in [0,V). Dijkstra interprets direction;
    Kruskal ignores direction. List position identifies loops/parallel edges
    independently. Constructing/editing this record performs no validation.
    """

    var source: Int
    var destination: Int
    var weight: Int64


@fieldwise_init
struct DijkstraResult(Copyable, Movable):
    """Owned shortest-path snapshot; copy/storage O(V+1), move O(1).

    distances[v] is exact or -1 if unreachable. parents[v] and parent_edges[v]
    identify the predecessor vertex and input edge index; both are -1 for the
    source and unreachable vertices. Parent chains end at the source even with
    zero-weight cycles. Lists hold no input references; caller edits are allowed
    but may break these invariants. Edge indices refer to original input order.
    """

    var distances: List[Int64]
    var parents: List[Int]
    var parent_edges: List[Int]


@fieldwise_init
struct MinimumSpanningForest(Copyable, Movable):
    """Owned undirected forest result; copy/storage O(V+1), move O(1).

    edge_indices gives original input indices in ascending (weight,index) order.
    total_weight is their exact Int64 sum. component_count includes isolated
    vertices; selected edge count is V-component_count. No input references;
    caller field edits may break these invariants. Empty gives [], 0, 0.
    """

    var edge_indices: List[Int]
    var total_weight: Int64
    var component_count: Int


@fieldwise_init
struct _RankedEdge(Copyable, Movable):
    var index: Int
    var weight: Int64


def _edge_before(a: _RankedEdge, b: _RankedEdge) -> Bool:
    return a.weight < b.weight or (a.weight == b.weight and a.index < b.index)


def _check_weighted_input(
    n: Int, edges: List[WeightedEdge], nonnegative: Bool
) raises:
    # Conservative limits keep offsets, queue growth and buffer bytes in Int.
    if n < 0 or n > Int.MAX // (2 * size_of[PriorityEntry[Int64]]()):
        raise Error("invalid weighted graph vertex count")
    if len(edges) > Int.MAX // (2 * size_of[_RankedEdge]()):
        raise Error("weighted graph edge storage is too large")
    for edge in edges:
        if edge.source < 0 or edge.source >= n:
            raise Error("weighted edge source out of range")
        if edge.destination < 0 or edge.destination >= n:
            raise Error("weighted edge destination out of range")
        if nonnegative and edge.weight < 0:
            raise Error("Dijkstra requires nonnegative weights")


def dijkstra(
    vertex_count: Int, edges: List[WeightedEdge], source: Int
) raises -> DijkstraResult:
    """Borrow directed edges; compute exact nonnegative Int64 shortest paths.

    Validate V, all endpoints and all weights before work allocation. Invalid
    source (including empty graph) raises. Loops/parallel/zero edges are valid.
    Raise if any reachable vertex's shortest distance exceeds Int64.MAX;
    overflowing nonoptimal walks do not cause failure. Unreachable is -1.
    Extract equal distances by vertex ID; strict improvements retain the first
    equal path, scanning outgoing edges in input order. Input is unchanged.
    O(V+E+(V+E)log(V+1)+1) total worst-case time, O(V+E+1) work/result space.
    Indexed heap holds at most V entries; buffer relocation totals O(V+1).
    No references escape; allocation failure follows stdlib behavior.
    """
    _check_weighted_input(vertex_count, edges, True)
    if source < 0 or source >= vertex_count:
        raise Error("Dijkstra source out of range")
    var n = vertex_count
    # Build CSR of edge indices, preserving input order within each row.
    var offsets = List[Int](length=n + 1, fill=0)
    for edge in edges:
        offsets[edge.source + 1] += 1
    for i in range(n):
        offsets[i + 1] += offsets[i]
    var cursor = offsets.copy()
    var indices = List[Int](length=len(edges), fill=0)
    for i in range(len(edges)):
        var u = edges[i].source
        indices[cursor[u]] = i
        cursor[u] += 1
    var distances = List[Int64](length=n, fill=-1)
    var parents = List[Int](length=n, fill=-1)
    var parent_edges = List[Int](length=n, fill=-1)
    var settled = List[Bool](length=n, fill=False)
    var overflowed = List[Bool](length=n, fill=False)
    var queue = IndexedPriorityQueue[Int64](n)
    distances[source] = 0
    queue.insert(source, 0)
    while len(queue):
        var entry = queue.pop_min()
        var u = entry.id
        settled[u] = True
        for position in range(offsets[u], offsets[u + 1]):
            var index = indices[position]
            var v = edges[index].destination
            if settled[v]:
                continue
            var weight = edges[index].weight
            if distances[u] > Int64.MAX - weight:
                overflowed[v] = True
                continue
            var candidate = distances[u] + weight
            if distances[v] == -1 or candidate < distances[v]:
                distances[v] = candidate
                parents[v] = u
                parent_edges[v] = index
                if queue.contains(v):
                    queue.change_priority(v, candidate)
                else:
                    queue.insert(v, candidate)
    # Every unrepresentable reachable path has a first edge crossing from a
    # representable prefix. A later finite alternative can resolve that flag.
    for v in range(n):
        if overflowed[v] and distances[v] == -1:
            raise Error("shortest distance exceeds Int64.MAX")
    return DijkstraResult(distances^, parents^, parent_edges^)


def _forest_weight(
    edges: List[WeightedEdge], selected: List[Int]
) raises -> Int64:
    # Selected weights are sorted. Add opposite signs whenever available so
    # intermediate overflow cannot reject a representable final sum.
    var split = 0
    while split < len(selected) and edges[selected[split]].weight < 0:
        split += 1
    var negative = 0
    var positive = split
    var total = Int64(0)
    while negative < split or positive < len(selected):
        var weight: Int64
        if positive < len(selected) and (total < 0 or negative == split):
            weight = edges[selected[positive]].weight
            positive += 1
        else:
            weight = edges[selected[negative]].weight
            negative += 1
        if weight > 0 and total > Int64.MAX - weight:
            raise Error("minimum spanning forest weight exceeds Int64.MAX")
        if weight < 0 and total < Int64.MIN - weight:
            raise Error("minimum spanning forest weight is below Int64.MIN")
        total += weight
    return total


def kruskal(
    vertex_count: Int, edges: List[WeightedEdge]
) raises -> MinimumSpanningForest:
    """Borrow edges as undirected; return a minimum spanning forest.

    Validate V and all endpoints before allocation. All Int64 weights allowed;
    loops are ignored, parallel/reversed edges are separate candidates. Process
    ascending (weight,input index), accepting edges joining distinct components.
    Disconnected/empty graphs succeed. Raise only if the final exact forest sum
    does not fit Int64, regardless of intermediate cancellation. Input unchanged.
    O(V+E log(E+1)+1) total worst-case time and O(V+E+1) work/result storage;
    DSU and geometric heap allocation costs are included over the whole run.
    Result indices refer to the original list order, with no borrowed references.
    Allocation failure follows stdlib behavior.
    """
    _check_weighted_input(vertex_count, edges, False)
    var components = DisjointSet(vertex_count)
    var queue = PriorityQueue[_RankedEdge, _edge_before]()
    for i in range(len(edges)):
        if edges[i].source != edges[i].destination:
            queue.push(_RankedEdge(i, edges[i].weight))
    var selected = List[Int](capacity=max(0, vertex_count - 1))
    while len(queue):
        var entry = queue.pop()
        var u = edges[entry.index].source
        var v = edges[entry.index].destination
        if not components.same(u, v):
            _ = components.merge(u, v)
            selected.append(entry.index)
    var total = _forest_weight(edges, selected)
    return MinimumSpanningForest(selected^, total, components.component_count())
