"""Capacity-scaled shortest augmenting paths; see docs/minimum-cost-flow.md."""

from std.bit import count_leading_zeros
from std.collections import ImmSpan, Span
from std.sys import size_of
from ._flow_network import CapacityEdge, ResidualArc
from .push_relabel import _push_relabel
from .indexed_priority_queue import IndexedPriorityQueue, PriorityEntry


comptime _Cost = SIMD[DType.int128, 1]
comptime _Total = SIMD[DType.int256, 1]


@fieldwise_init
struct CostEdge(Copyable, Movable):
    """Directed (source, destination, capacity, cost); O(1) copy/move.

    Construction is unchecked. Solver requires dense endpoints and nonnegative
    Int64 capacity and per-unit cost, including on unused edges and loops.
    Each input position identifies a separate edge.
    """

    var source: Int
    var destination: Int
    var capacity: Int64
    var cost: Int64


@fieldwise_init
struct MinCostFlowResult(Copyable, Movable):
    """Owned optimum snapshot; O(E+1) storage/copy, O(1) move.

    value is the maximum flow up to the requested limit; total_cost is the
    minimum cost at that value. edge_flows follows input order. residual_arcs
    uses the same forward/reverse pairing as MaxFlowResult (2*i, 2*i+1).
    Reverse costs are implicit negations of original costs. No references
    escape; editing input does not update this snapshot. Caller edits may
    invalidate its invariants. Equal optima need not match other solvers.
    """

    var value: Int64
    var total_cost: Int64
    var edge_flows: List[Int64]
    var residual_arcs: List[ResidualArc]


struct _CostNetwork(Movable):
    """A residual network with signed costs, imbalances and potentials.

    Arcs 2*i and 2*i+1 are opposite directions of edge i, costing costs[i]
    and its negation. The reduced cost of an arc (u,v) is its cost plus
    potential[u]-potential[v].
    """

    var arcs: List[ResidualArc]
    var costs: List[Int64]
    var offsets: List[Int]
    var indices: List[Int]
    var excess: List[_Cost]
    var potential: List[_Cost]
    var distance: List[_Cost]
    var parent: List[Int]
    # Vertices with a tentative distance in the current search.
    var reached: List[Int]
    # No path of the current scale leads from these to a large deficit.
    var closed: List[Bool]
    var queue: IndexedPriorityQueue[_Cost]

    def __init__(
        out self, n: Int, var arcs: List[ResidualArc], var costs: List[Int64]
    ) raises:
        """Index validated paired arcs by tail in input order. O(V+E)."""
        var offsets = List[Int](length=n + 1, fill=0)
        for arc in arcs:
            offsets[arc.source + 1] += 1
        for v in range(n):
            offsets[v + 1] += offsets[v]
        var cursor = offsets.copy()
        var indices = List[Int](length=len(arcs), fill=0)
        for a in range(len(arcs)):
            var u = arcs[a].source
            indices[cursor[u]] = a
            cursor[u] += 1
        self.arcs = arcs^
        self.costs = costs^
        self.offsets = offsets^
        self.indices = indices^
        self.excess = List[_Cost](length=n, fill=0)
        self.potential = List[_Cost](length=n, fill=0)
        self.distance = List[_Cost](length=n, fill=-1)
        self.parent = List[Int](length=n, fill=-1)
        self.reached = List[Int]()
        self.closed = List[Bool](length=n, fill=False)
        self.queue = IndexedPriorityQueue[_Cost](n)

    def reduced_cost(self, a: Int) -> _Cost:
        ref arc = self.arcs[a]
        var cost = _Cost(self.costs[a // 2])
        return (
            (cost if a % 2 == 0 else -cost)
            + self.potential[arc.source]
            - self.potential[arc.destination]
        )

    def start(mut self, v: Int, distance: _Cost) raises:
        self.distance[v] = distance
        self.reached.append(v)
        self.queue.insert(v, distance)

    def search(mut self, scale: Int64, deficit: _Cost) raises -> Int:
        """Run Dijkstra over arcs of residual capacity at least scale.

        Return the first settled vertex of excess at most -deficit, or -1.
        Settled vertices have distances no larger than the returned one.
        """
        while len(self.queue):
            var u = self.queue.peek_min_ref().id
            _ = self.queue._remove_retaining_capacity(u)
            if self.excess[u] <= -deficit:
                return u
            for position in range(self.offsets[u], self.offsets[u + 1]):
                var a = self.indices[position]
                var v = self.arcs[a].destination
                if self.arcs[a].remaining < scale:
                    continue
                var candidate = self.distance[u] + self.reduced_cost(a)
                if self.distance[v] < 0:
                    self.start(v, candidate)
                elif candidate < self.distance[v]:
                    self.distance[v] = candidate
                    self.queue.change_priority(v, candidate)
                else:
                    continue
                self.parent[v] = a
        return -1

    def reset_search(mut self):
        for v in self.reached:
            self.distance[v] = -1
            self.parent[v] = -1
        self.reached.clear()
        self.queue.clear()

    def saturate(mut self, scale: Int64):
        """Fill every arc of negative reduced cost and enough capacity."""
        for a in range(len(self.arcs)):
            var amount = self.arcs[a].remaining
            if amount >= scale and self.reduced_cost(a) < 0:
                self.arcs[a].remaining = 0
                self.arcs[a ^ 1].remaining += amount
                self.excess[self.arcs[a].source] -= _Cost(amount)
                self.excess[self.arcs[a].destination] += _Cost(amount)

    def drain(mut self, root: Int, scale: Int64) raises:
        """Send excess from root along cheapest paths of the given scale."""
        var enough = _Cost(scale)
        while self.excess[root] >= enough and not self.closed[root]:
            self.start(root, 0)
            var sink = self.search(scale, enough)
            if sink < 0:
                # The reached set has no exit of this scale. Later paths
                # avoid it, so its other vertices need no search either.
                for v in self.reached:
                    self.closed[v] = True
                self.reset_search()
                return
            var amount = min(self.excess[root], -self.excess[sink])
            var v = sink
            while v != root:
                var a = self.parent[v]
                amount = min(amount, _Cost(self.arcs[a].remaining))
                v = self.arcs[a].source
            v = sink
            while v != root:
                var a = self.parent[v]
                self.arcs[a].remaining -= Int64(amount)
                self.arcs[a ^ 1].remaining += Int64(amount)
                v = self.arcs[a].source
            self.excess[root] -= amount
            self.excess[sink] += amount
            # Shifting only nearer vertices keeps reduced costs nonnegative
            # and makes them zero along the path.
            var last = self.distance[sink]
            for w in self.reached:
                self.potential[w] += min(self.distance[w] - last, _Cost(0))
            self.reset_search()

    def optimize(mut self) raises:
        """Balance all excess at minimum cost.

        Some flow within the residual capacities must do so. Afterwards every
        residual arc has nonnegative reduced cost.
        """
        var n = len(self.excess)
        var largest = Int64(0)
        for value in self.excess:
            largest = max(largest, Int64(value))
        for a in range(len(self.arcs)):
            if self.reduced_cost(a) < 0:
                largest = max(largest, self.arcs[a].remaining)
        if largest == 0:
            return
        var scale = Int64(1) << (63 - count_leading_zeros(largest))
        while scale:
            self.saturate(scale)
            for v in range(n):
                self.closed[v] = False
            for v in range(n):
                self.drain(v, scale)
            scale >>= 1

    def shortest_prices(mut self) raises -> List[_Cost]:
        """Distances over residual arcs from a free source to all vertices.

        Requires an optimal flow. O((V+E) log V) by Dijkstra.
        """
        var n = len(self.excess)
        var top = _Cost(0)
        for p in self.potential:
            top = max(top, p)
        for v in range(n):
            self.closed[v] = False
            self.start(v, top - self.potential[v])
        # Balanced vertices never end the search.
        _ = self.search(1, 1)
        var prices = List[_Cost](capacity=n)
        for v in range(n):
            prices.append(self.distance[v] - top + self.potential[v])
        self.reset_search()
        return prices^

    def total_cost(self) -> _Total:
        """Cost of the flow recorded in the reverse arcs."""
        var total = _Total(0)
        for i in range(len(self.costs)):
            total += _Total(
                _Cost(self.arcs[2 * i + 1].remaining) * _Cost(self.costs[i])
            )
        return total

    def take_arcs(deinit self) -> List[ResidualArc]:
        return self.arcs^


def min_cost_flow(
    vertex_count: Int,
    edges: List[CostEdge],
    source: Int,
    sink: Int,
    *,
    flow_limit: Optional[Int64] = None,
) raises -> MinCostFlowResult:
    """Borrow a List with the same contract as the span overload."""
    return min_cost_flow(
        vertex_count, Span(edges), source, sink, flow_limit=flow_limit
    )


def min_cost_flow(
    vertex_count: Int,
    edges: ImmSpan[CostEdge, _],
    source: Int,
    sink: Int,
    *,
    flow_limit: Optional[Int64] = None,
) raises -> MinCostFlowResult:
    """Borrow edges and solve minimum-cost maximum flow from zero.

    None means unlimited; a nonnegative limit maximizes value up to that limit,
    without requiring feasibility of the full limit. Empty edges return zero
    for valid distinct terminals. Loops have zero flow; parallel/antiparallel
    edges are independent. Validate all inputs even for limit zero. Invalid
    inputs or unrepresentable optimum value/cost raise without partial output
    or input mutation. Int128 distances allow paths outside Int64; only result
    arithmetic is restricted to Int64. Allocation failure uses stdlib behavior.
    Deterministic ties use vertex ID and input arc order. No warm start.
    Compute the value F by push-relabel, then send it by capacity scaling:
    O(1+(V+E) log(F+1)) searches of O((V+E) log(V+1)) each in the worst case,
    on top of the O(1+V+VE+V^2 sqrt(E)) maximum flow. O(V+E+1) total space.
    """
    if vertex_count < 0 or vertex_count > Int.max // (
        2 * size_of[PriorityEntry[_Cost]]()
    ):
        raise Error("invalid cost-flow vertex count")
    if len(edges) > Int.max // (4 * size_of[ResidualArc]()):
        raise Error("cost-flow edge storage is too large")
    if source < 0 or source >= vertex_count:
        raise Error("cost-flow source out of range")
    if sink < 0 or sink >= vertex_count or source == sink:
        raise Error("cost-flow sink must be valid and distinct")
    if flow_limit and flow_limit.value() < 0:
        raise Error("flow limit must be nonnegative")
    for edge in edges:
        if edge.source < 0 or edge.source >= vertex_count:
            raise Error("cost edge source out of range")
        if edge.destination < 0 or edge.destination >= vertex_count:
            raise Error("cost edge destination out of range")
        if edge.capacity < 0 or edge.cost < 0:
            raise Error(
                "minimum-cost flow requires nonnegative capacity and cost"
            )

    var flow = _Cost(0)
    if not flow_limit or flow_limit.value() > 0:
        # A new source edge caps the value at the limit.
        var network = List[CapacityEdge](capacity=len(edges) + 1)
        for edge in edges:
            network.append(
                CapacityEdge(edge.source, edge.destination, edge.capacity)
            )
        if flow_limit:
            network.append(
                CapacityEdge(vertex_count, source, flow_limit.value())
            )
            flow = _push_relabel(
                vertex_count + 1, Span(network), vertex_count, sink
            )[0]
        else:
            flow = _push_relabel(vertex_count, Span(network), source, sink)[0]
    if flow > _Cost(Int64.max):
        raise Error("minimum-cost flow value exceeds Int64.max")

    var arcs = List[ResidualArc](capacity=2 * len(edges))
    var costs = List[Int64](capacity=len(edges))
    for edge in edges:
        arcs.append(ResidualArc(edge.source, edge.destination, edge.capacity))
        arcs.append(ResidualArc(edge.destination, edge.source, 0))
        costs.append(edge.cost)
    var solver = _CostNetwork(vertex_count, arcs^, costs^)
    solver.excess[source] = flow
    solver.excess[sink] = -flow
    solver.optimize()

    var total = solver.total_cost()
    if total > _Total(Int64.max):
        raise Error("minimum-cost flow total cost exceeds Int64.max")
    var residual = solver^.take_arcs()
    var flows = List[Int64](capacity=len(edges))
    for i in range(len(edges)):
        flows.append(residual[2 * i + 1].remaining)
    return MinCostFlowResult(Int64(flow), Int64(total), flows^, residual^)
