"""Checked Int64 shortest paths and spanning forests; CLRS fourth edition 21–22.

See docs/weighted-graph-algorithms.md for invariants and arithmetic contracts.
"""

from std.collections import ImmSpan, Span
from std.sys import size_of
from ._parent_path import _parent_path
from .disjoint_set import DisjointSet
from .indexed_priority_queue import PriorityEntry
from .dijkstra_queue import DijkstraQueue, FibonacciDijkstraQueue
from .priority_queue import PriorityQueue


@fieldwise_init
struct WeightedEdge(Copyable, Movable):
    """Scalar edge record (source, destination, Int64 weight); O(1) copy/move.

    Functions validate endpoints in [0,V). Shortest paths interpret direction;
    Kruskal ignores direction. Input position identifies loops/parallel edges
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

    def path_to(self, vertex: Int) raises -> List[Int]:
        """Own the vertices of a shortest path from the source to vertex.

        Both ends are included. The source gives itself and an unreachable
        vertex gives []. Raise for an invalid vertex. O(1+path
        length) time and space. No references escape.
        """
        if vertex < 0 or vertex >= len(self.distances):
            raise Error("path target out of range")
        return _parent_path(self.parents, self.distances[vertex] >= 0, vertex)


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


def _check_weighted_input[
    nonnegative: Bool = False
](n: Int, edges: ImmSpan[WeightedEdge, _]) raises:
    # Conservative limits keep offsets, queue growth and buffer bytes in Int.
    if n < 0 or n > Int.max // (2 * size_of[PriorityEntry[Int64]]()):
        raise Error("invalid weighted graph vertex count")
    if len(edges) > Int.max // (2 * size_of[_RankedEdge]()):
        raise Error("weighted graph edge storage is too large")
    for edge in edges:
        if edge.source < 0 or edge.source >= n:
            raise Error("weighted edge source out of range")
        if edge.destination < 0 or edge.destination >= n:
            raise Error("weighted edge destination out of range")
        comptime if nonnegative:
            if edge.weight < 0:
                raise Error("shortest-path search requires nonnegative weights")


def _weighted_adjacency(
    n: Int, edges: ImmSpan[WeightedEdge, _]
) -> Tuple[List[Int], List[Int]]:
    # Requires validated endpoints and storage bounds.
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
    return offsets^, indices^


def dijkstra[
    Queue: DijkstraQueue = FibonacciDijkstraQueue
](
    vertex_count: Int, edges: List[WeightedEdge], source: Int
) raises -> DijkstraResult:
    """Borrow a List with the same contract as the span overload."""
    return dijkstra[Queue](vertex_count, Span(edges), source)


def dijkstra[
    Queue: DijkstraQueue = FibonacciDijkstraQueue
](
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _], source: Int
) raises -> DijkstraResult:
    """Borrow directed edges; compute exact nonnegative Int64 shortest paths.

    Validate V, all endpoints and all weights before work allocation. Invalid
    source (including empty graph) raises. Loops/parallel/zero edges are valid.
    Raise if any reachable vertex's shortest distance exceeds Int64.max;
    overflowing nonoptimal walks do not cause failure. Unreachable is -1.
    Extract equal distances by vertex ID; strict improvements retain the first
    equal path, scanning outgoing edges in input order. Input is unchanged.
    Each built-in queue holds at most V entries. Fibonacci (default) takes
    O(E+V log(V+1)+1) time. Indexed takes O(V+E+(V+E)log(V+1)+1), often
    faster on sparse graphs with few distance decreases.
    Both use O(V+E+1) work and result space. Other queues determine
    the cost of at most E+1 improvements and V extractions.
    No references escape; allocation failure follows stdlib behavior.
    """
    _check_weighted_input[nonnegative=True](vertex_count, edges)
    if source < 0 or source >= vertex_count:
        raise Error("Dijkstra source out of range")
    var n = vertex_count
    var queue = Queue(n)
    var offsets, indices = _weighted_adjacency(n, edges)
    var distances = List[Int64](length=n, fill=-1)
    var parents = List[Int](length=n, fill=-1)
    var parent_edges = List[Int](length=n, fill=-1)
    var settled = List[Bool](length=n, fill=False)
    var overflowed = List[Bool](length=n, fill=False)
    distances[source] = 0
    queue.improve(source, 0)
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
            if distances[u] > Int64.max - weight:
                overflowed[v] = True
                continue
            var candidate = distances[u] + weight
            if distances[v] == -1 or candidate < distances[v]:
                distances[v] = candidate
                parents[v] = u
                parent_edges[v] = index
                queue.improve(v, candidate)
    # Every unrepresentable reachable path has a first edge crossing from a
    # representable prefix. A later finite alternative can resolve that flag.
    for v in range(n):
        if overflowed[v] and distances[v] == -1:
            raise Error("shortest distance exceeds Int64.max")
    return DijkstraResult(distances^, parents^, parent_edges^)


def _forest_weight(
    edges: ImmSpan[WeightedEdge, _], selected: List[Int]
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
        if weight > 0 and total > Int64.max - weight:
            raise Error("minimum spanning forest weight exceeds Int64.max")
        if weight < 0 and total < Int64.min - weight:
            raise Error("minimum spanning forest weight is below Int64.min")
        total += weight
    return total


def kruskal(
    vertex_count: Int, edges: List[WeightedEdge]
) raises -> MinimumSpanningForest:
    """Borrow a List with the same contract as the span overload."""
    return kruskal(vertex_count, Span(edges))


def kruskal(
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _]
) raises -> MinimumSpanningForest:
    """Borrow edges as undirected; return a minimum spanning forest.

    Validate V and all endpoints before allocation. All Int64 weights allowed;
    loops are ignored, parallel/reversed edges are separate candidates. Process
    ascending (weight,input index), accepting edges joining distinct components.
    Disconnected/empty graphs succeed. Raise only if the final exact forest sum
    does not fit Int64, regardless of intermediate cancellation. Input unchanged.
    O(V+E log(E+1)+1) total worst-case time and O(V+E+1) work/result storage;
    DSU and geometric heap allocation costs are included over the whole run.
    Result indices refer to the input order, with no borrowed references.
    Allocation failure follows stdlib behavior.
    """
    var selected, count = _select_forest(vertex_count, edges)
    var total = _forest_weight(edges, selected)
    return MinimumSpanningForest(selected^, total, count)


def _select_forest(
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _]
) raises -> Tuple[List[Int], Int]:
    """Kruskal selection before applying the caller's sum representation."""
    _check_weighted_input(vertex_count, edges)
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
    return selected^, components.component_count()


@fieldwise_init
struct BellmanFordResult(Copyable, Movable):
    """Owned shortest-path snapshot; copy/storage/destruction O(V+1), move O(1).

    If has_negative_cycle is true, a source-reachable negative cycle exists
    and all lists are empty. Otherwise lists have length V: reachable marks
    finite distances, distances is zero for unreachable vertices, and parents
    and parent_edges are -1 for source/unreachable vertices. Other entries give
    predecessor vertices and original input edge indices. Parent chains end at
    source. No input references escape; caller edits may break these invariants.
    """

    var has_negative_cycle: Bool
    var distances: List[Int64]
    var reachable: List[Bool]
    var parents: List[Int]
    var parent_edges: List[Int]

    def path_to(self, vertex: Int) raises -> List[Int]:
        """Own the vertices of a shortest path from the source to vertex.

        Both ends are included. The source gives itself and an unreachable
        vertex gives []. Raise for an invalid vertex or a negative cycle. O(1+path
        length) time and space. No references escape.
        """
        if self.has_negative_cycle:
            raise Error("no shortest paths with a negative cycle")
        if vertex < 0 or vertex >= len(self.reachable):
            raise Error("path target out of range")
        return _parent_path(self.parents, self.reachable[vertex], vertex)


def bellman_ford(
    vertex_count: Int, edges: List[WeightedEdge], source: Int
) raises -> BellmanFordResult:
    """Borrow a List with the same contract as the span overload."""
    return bellman_ford(vertex_count, Span(edges), source)


def bellman_ford(
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _], source: Int
) raises -> BellmanFordResult:
    """Borrow directed Int64 edges; find shortest paths or a negative cycle.

    Validate vertex count and every endpoint as for dijkstra. Invalid source
    (including V=0) raises. All Int64 weights, loops and parallel edges are valid.
    Only source-reachable negative cycles set has_negative_cycle; in that case
    return empty lists, even if a finite distance elsewhere would overflow.
    Otherwise raise if any shortest distance lies outside Int64. Intermediate
    walks outside Int64 do not raise. Input is unchanged; no references escape.
    Synchronous relaxation scans input order and retains the first equal path.
    O(V+VE+1) worst-case time, O(V+1) auxiliary/output storage. Allocation failure
    follows stdlib behavior. See docs/weighted-graph-algorithms.md for proof.
    """
    _check_weighted_input(vertex_count, edges)
    if source < 0 or source >= vertex_count:
        raise Error("Bellman-Ford source out of range")
    # Synchronous rounds consider at most V edges per walk. With V < 2^63
    # and Int64 weights, exact walk sums fit int128; MAX is a safe infinity.
    comptime Wide = SIMD[DType.int128, 1]
    var n = vertex_count
    var distances = List[Wide](length=n, fill=Wide.max)
    distances[source] = 0
    var pending = distances.copy()
    var parents = List[Int](length=n, fill=-1)
    var parent_edges = List[Int](length=n, fill=-1)
    var changed = List[Int](capacity=n)
    for round_index in range(n):
        for index in range(len(edges)):
            var u = edges[index].source
            var v = edges[index].destination
            if distances[u] == Wide.max:
                continue
            var candidate = distances[u] + Wide(edges[index].weight)
            if candidate < pending[v]:
                if pending[v] == distances[v]:
                    changed.append(v)
                pending[v] = candidate
                parents[v] = u
                parent_edges[v] = index
        if not len(changed):
            break
        if round_index == n - 1:
            return BellmanFordResult(
                True, List[Int64](), List[Bool](), List[Int](), List[Int]()
            )
        # Commit only touched vertices, avoiding an O(V) copy in every round.
        for v in changed:
            distances[v] = pending[v]
        changed.clear()
    return _signed_paths(distances, parents^, parent_edges^)


def _signed_paths(
    distances: List[SIMD[DType.int128, 1]],
    var parents: List[Int],
    var parent_edges: List[Int],
) raises -> BellmanFordResult:
    comptime Wide = SIMD[DType.int128, 1]
    var n = len(distances)
    var output = List[Int64](length=n, fill=0)
    var reachable = List[Bool](length=n, fill=False)
    for v in range(n):
        if distances[v] == Wide.max:
            continue
        if distances[v] < Wide(Int64.min) or distances[v] > Wide(Int64.max):
            raise Error("shortest distance is outside Int64")
        output[v] = Int64(distances[v])
        reachable[v] = True
    return BellmanFordResult(
        False, output^, reachable^, parents^, parent_edges^
    )
