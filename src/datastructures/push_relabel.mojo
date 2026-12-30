"""Highest-label push-relabel. See docs/blue1/push_relabel.md."""

from std.collections import ImmSpan
from ._flow_network import (
    CapacityEdge,
    ResidualArc,
    MaxFlowResult,
    _build_residual,
    _flow_result,
)


comptime _Excess = SIMD[DType.int128, 1]


def push_relabel_max_flow[
    use_gap: Bool = True
](
    n: Int, edges: List[CapacityEdge], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Borrow a List with the same contract as the span overload."""
    return push_relabel_max_flow[use_gap](n, Span(edges), source, sink)


def push_relabel_max_flow[
    use_gap: Bool = True
](
    n: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> MaxFlowResult:
    """Own a feasible maximum flow and a minimum cut for borrowed edges.

    Require distinct valid dense terminals, valid endpoints and nonnegative
    Int64 capacities. Empty edges give zero. Loops carry zero. Invalid
    input, storage bounds or a maximum above Int64.max raise. Flow and
    residual pairs retain original edge positions. Highest-label selection
    gives O(1+V+VE+V^2 sqrt(E)) worst-case time and O(V+E+1) space. Set
    use_gap=False to skip raising regions separated from the sink by a
    missing height. The choice may affect individual edge flows,
    preserving optimality and cut.
    """
    var value, arcs, side = _push_relabel[use_gap](n, edges, source, sink)
    if value > _Excess(Int64.max):
        raise Error("maximum flow exceeds Int64.max")
    return _flow_result(edges, Int64(value), arcs^, side^)


struct _Preflow[use_gap: Bool]:
    """A preflow with valid heights and its active vertices by height.

    Every positive residual arc (u,v) has height[u] <= height[v]+1. Buckets
    are intrusive lists, since a vertex is active at most once.
    """

    var n: Int
    var source: Int
    var sink: Int
    var arcs: List[ResidualArc]
    var offsets: List[Int]
    var indices: List[Int]
    var excess: List[_Excess]
    var height: List[Int]
    var current: List[Int]
    # Only vertices below this height are bucketed and discharged.
    var ceiling: Int
    var highest: Int
    var active: List[Int]
    var next_active: List[Int]
    # All vertices below height n, doubly linked for removal by a relabel.
    var level: List[Int]
    var next: List[Int]
    var prev: List[Int]
    # Rows scanned by relabels since heights were last exact.
    var work: Int

    def __init__(
        out self,
        n: Int,
        edges: ImmSpan[CapacityEdge, _],
        source: Int,
        sink: Int,
    ) raises:
        self.arcs, self.offsets, self.indices = _build_residual(
            n, edges, source, sink
        )
        self.n = n
        self.source = source
        self.sink = sink
        self.excess = List[_Excess](length=n, fill=0)
        self.height = List[Int](length=n, fill=0)
        self.current = List[Int]()
        self.ceiling = n
        self.highest = -1
        self.active = List[Int]()
        self.next_active = List[Int](length=n, fill=-1)
        self.level = List[Int]()
        self.next = List[Int](length=n if Self.use_gap else 0, fill=-1)
        self.prev = List[Int](length=n if Self.use_gap else 0, fill=-1)
        self.work = 0
        for pos in range(self.offsets[source], self.offsets[source + 1]):
            var a = self.indices[pos]
            var v = self.arcs[a].destination
            var amount = self.arcs[a].remaining
            if not amount or v == source:
                continue
            self.excess[v] += _Excess(amount)
            self.excess[source] -= _Excess(amount)
            self.arcs[a].remaining = 0
            self.arcs[a ^ 1].remaining += amount
        self.relabel_all()

    def activate(mut self, v: Int):
        var h = self.height[v]
        if h < self.ceiling:
            self.next_active[v] = self.active[h]
            self.active[h] = v
            self.highest = max(self.highest, h)

    def enter_level(mut self, v: Int):
        comptime if Self.use_gap:
            var h = self.height[v]
            if h < self.n:
                var first = self.level[h]
                self.next[v] = first
                self.prev[v] = -1
                if first != -1:
                    self.prev[first] = v
                self.level[h] = v

    def leave_level(mut self, v: Int):
        comptime if Self.use_gap:
            var h = self.height[v]
            if h < self.n:
                if self.prev[v] == -1:
                    self.level[h] = self.next[v]
                else:
                    self.next[self.prev[v]] = self.next[v]
                if self.next[v] != -1:
                    self.prev[self.next[v]] = self.prev[v]

    def relabel_all(mut self):
        """Set exact residual distances to the sink, or n plus those to
        the source. Exact labels are the largest valid ones. O(V+E)."""
        var n = self.n
        for v in range(n):
            self.height[v] = -1
        self.height[self.source] = n
        self.height[self.sink] = 0
        var reached = List[Int](capacity=n)
        var head = 0
        for root in [self.sink, self.source]:
            reached.append(root)
            while head < len(reached):
                var u = reached[head]
                head += 1
                for pos in range(self.offsets[u], self.offsets[u + 1]):
                    var a = self.indices[pos]
                    var v = self.arcs[a].destination
                    if self.height[v] == -1 and self.arcs[a ^ 1].remaining:
                        self.height[v] = self.height[u] + 1
                        reached.append(v)
        self.current = self.offsets.copy()
        self.active = List[Int](length=2 * n, fill=-1)
        comptime if Self.use_gap:
            self.level = List[Int](length=n, fill=-1)
        self.highest = -1
        for v in range(n):
            if self.height[v] == -1:
                # No residual path to a terminal, so no excess can arrive.
                self.height[v] = 2 * n - 1
            self.enter_level(v)
            if self.excess[v] > 0 and v != self.sink:
                self.activate(v)
        self.work = 0

    def raise_gap(mut self, var h: Int):
        """Lift every vertex in levels h to n-1 above the source.

        Levels below n are contiguous, so the first empty one ends the scan.
        """
        while h < self.n and self.level[h] != -1:
            var v = self.level[h]
            while v != -1:
                self.height[v] = self.n + 1
                self.current[v] = self.offsets[v]
                self.work += 1
                v = self.next[v]
            self.level[h] = -1
            h += 1

    def relabel(mut self, u: Int):
        """Raise u, whose row holds no admissible arc, as far as valid."""
        comptime if Self.use_gap:
            var h = self.height[u]
            if h < self.n and self.level[h] == u and self.next[u] == -1:
                # Only u could leave levels h and above for level h-1, and
                # its exhausted cursor rules that out.
                self.raise_gap(h)
                return
        self.leave_level(u)
        # Positive excess implies a nonloop residual path back to the
        # source. Its first arc bounds the new height by 2n-1.
        var lowest = 2 * self.n
        for pos in range(self.offsets[u], self.offsets[u + 1]):
            var a = self.indices[pos]
            var v = self.arcs[a].destination
            if self.arcs[a].remaining and v != u and self.height[v] < lowest:
                lowest = self.height[v]
                self.current[u] = pos
        self.height[u] = lowest + 1
        self.work += 8 + self.offsets[u + 1] - self.offsets[u]
        self.enter_level(u)

    def discharge(mut self, u: Int):
        while self.excess[u] > 0 and self.height[u] < self.ceiling:
            if self.current[u] == self.offsets[u + 1]:
                self.relabel(u)
                continue
            var a = self.indices[self.current[u]]
            var v = self.arcs[a].destination
            if (
                not self.arcs[a].remaining
                or self.height[u] != self.height[v] + 1
            ):
                self.current[u] += 1
                continue
            var amount = min(self.excess[u], _Excess(self.arcs[a].remaining))
            if self.excess[v] == 0 and v != self.source and v != self.sink:
                self.activate(v)
            self.excess[u] -= amount
            self.excess[v] += amount
            self.arcs[a].remaining -= Int64(amount)
            self.arcs[a ^ 1].remaining += Int64(amount)

    def run(mut self):
        # First fix the cut: excess at height n or more cannot reach the
        # sink. Then return all of it along exact distances to the source.
        self.discharge_all()
        self.ceiling = 2 * self.n
        for v in range(self.n):
            if self.excess[v] > 0 and v != self.sink:
                self.relabel_all()
                self.discharge_all()
                return

    def discharge_all(mut self):
        # Repeating the search only after as much relabeling work keeps
        # its total cost within that of the relabels.
        var limit = 6 * self.n + len(self.arcs)
        while self.highest >= 0:
            var u = self.active[self.highest]
            if u == -1:
                self.highest -= 1
                continue
            self.active[self.highest] = self.next_active[u]
            self.discharge(u)
            if self.work > limit:
                self.relabel_all()

    def source_side(self) -> List[Bool]:
        """Mark residual reachability from the source. O(V+E).

        This gives a cut even when the flow contains a circulation.
        """
        var side = List[Bool](length=self.n, fill=False)
        side[self.source] = True
        var reached: List[Int] = [self.source]
        while reached:
            var u = reached.pop()
            for pos in range(self.offsets[u], self.offsets[u + 1]):
                ref arc = self.arcs[self.indices[pos]]
                if arc.remaining and not side[arc.destination]:
                    side[arc.destination] = True
                    reached.append(arc.destination)
        return side^

    def take_arcs(deinit self) -> List[ResidualArc]:
        return self.arcs^


def _push_relabel[
    use_gap: Bool = True
](
    n: Int, edges: ImmSpan[CapacityEdge, _], source: Int, sink: Int
) raises -> Tuple[_Excess, List[ResidualArc], List[Bool]]:
    # Keep aggregate flow wide for circulation reductions as well.
    var preflow = _Preflow[use_gap](n, edges, source, sink)
    preflow.run()
    var side = preflow.source_side()
    var value = preflow.excess[sink]
    return (value, preflow^.take_arcs(), side^)
