"""Global minimum cut by maximum-adjacency contraction.

See docs/blue1/global_min_cut.md for the proof and bounds.
"""

from std.collections import Span
from .addressable_fibonacci_heap import AddressableFibonacciHeap
from .slot_arena import SlotKey
from .weighted_graph_algorithms import WeightedEdge, _check_weighted_input


comptime _Weight = SIMD[DType.int128, 1]


@fieldwise_init
struct GlobalCut(Copyable, Movable):
    """Own the cut weight and the flags of one nonempty proper side."""

    var weight: Int64
    var side: List[Bool]


@fieldwise_init
struct _Attachment(Copyable, Movable):
    var score: _Weight
    var vertex: Int


def _stronger(a: _Attachment, b: _Attachment) -> Bool:
    return a.score > b.score or (a.score == b.score and a.vertex < b.vertex)


comptime _AttachmentHeap = AddressableFibonacciHeap[_Attachment, _stronger]


struct _CutGraph(Movable, Sized):
    """Symmetric weighted rows without loops. O(V+E) storage."""

    var offsets: List[Int]
    var heads: List[Int]
    var weights: List[_Weight]

    def __init__(out self, n: Int, edges: List[WeightedEdge]):
        """Build rows from validated input, dropping loops and zero weights."""
        self.offsets = List[Int](length=n + 1, fill=0)
        for e in edges:
            if e.source != e.destination and e.weight > 0:
                self.offsets[e.source + 1] += 1
                self.offsets[e.destination + 1] += 1
        for v in range(n):
            self.offsets[v + 1] += self.offsets[v]
        var cursor = self.offsets.copy()
        self.heads = List[Int](length=self.offsets[n], fill=0)
        self.weights = List[_Weight](length=self.offsets[n], fill=0)
        for e in edges:
            if e.source != e.destination and e.weight > 0:
                var i = cursor[e.source]
                var j = cursor[e.destination]
                self.heads[i] = e.destination
                self.heads[j] = e.source
                self.weights[i] = _Weight(e.weight)
                self.weights[j] = _Weight(e.weight)
                cursor[e.source] += 1
                cursor[e.destination] += 1

    def __init__(out self, var offsets: List[Int], capacity: Int):
        self.offsets = offsets^
        self.heads = List[Int](capacity=capacity)
        self.weights = List[_Weight](capacity=capacity)

    def __len__(self) -> Int:
        return len(self.offsets) - 1

    def contract(self, label: List[Int], count: Int) -> Self:
        """Merge equal labels in [0,count), adding parallel weights. O(V+E)."""
        var n = len(self)
        var first = List[Int](length=count + 1, fill=0)
        for c in label:
            first[c + 1] += 1
        for c in range(count):
            first[c + 1] += first[c]
        var members = List[Int](length=n, fill=0)
        var cursor = first.copy()
        for v in range(n):
            members[cursor[label[v]]] = v
            cursor[label[v]] += 1

        # slot[d] is the position of neighbor d if it lies in this row.
        var slot = List[Int](length=count, fill=-1)
        var result = Self(List[Int](capacity=count + 1), len(self.heads))
        result.offsets.append(0)
        for c in range(count):
            var begin = result.offsets[c]
            for m in range(first[c], first[c + 1]):
                var v = members[m]
                for i in range(self.offsets[v], self.offsets[v + 1]):
                    var d = label[self.heads[i]]
                    if d == c:
                        continue
                    if slot[d] < begin:
                        slot[d] = len(result.heads)
                        result.heads.append(d)
                        result.weights.append(self.weights[i])
                    else:
                        result.weights[slot[d]] += self.weights[i]
            result.offsets.append(len(result.heads))
        return result^


def _root(mut parent: List[Int], var v: Int) -> Int:
    while parent[v] != v:
        parent[v] = parent[parent[v]]
        v = parent[v]
    return v


def _heavy_labels(
    graph: _CutGraph, bound: _Weight
) raises -> Tuple[List[Int], Int]:
    """Label groups whose members no cut lighter than bound separates.

    One maximum-adjacency scan in O(E+V log V). If every degree is at
    least bound > 0, at least one pair is joined.
    """
    var n = len(graph)
    var score = List[_Weight](length=n, fill=0)
    var scanned = List[Bool](length=n, fill=False)
    var parent = List[Int](capacity=n)
    var keys = List[SlotKey](capacity=n)
    var heap = _AttachmentHeap()
    for v in range(n):
        parent.append(v)
        keys.append(heap.push(_Attachment(0, v)))
    while len(heap):
        var u = heap.pop().vertex
        scanned[u] = True
        for i in range(graph.offsets[u], graph.offsets[u + 1]):
            var v = graph.heads[i]
            # Attachments at or above the bound are interchangeable.
            if scanned[v] or score[v] >= bound:
                continue
            score[v] += graph.weights[i]
            if score[v] >= bound:
                var a = _root(parent, u)
                var b = _root(parent, v)
                parent[max(a, b)] = min(a, b)
            heap.increase(keys[v], _Attachment(min(score[v], bound), v))

    var label = List[Int](length=n, fill=-1)
    var count = 0
    for v in range(n):
        var r = _root(parent, v)
        if r == v:
            label[v] = count
            count += 1
        else:
            label[v] = label[r]
    return label^, count


def _minimum_cut(
    n: Int, edges: List[WeightedEdge]
) raises -> Tuple[_Weight, List[Bool]]:
    """Solve validated input with n >= 2, retaining the exact wide weight."""
    var group = List[Int](capacity=n)
    for v in range(n):
        group.append(v)
    var graph = _CutGraph(n, edges).contract(group, n)
    var side = List[Bool](length=n, fill=False)
    var best = _Weight.max
    while True:
        # Each contracted vertex is one side of a cut of the input.
        var lightest = -1
        for v in range(len(graph)):
            var degree = _Weight(0)
            for i in range(graph.offsets[v], graph.offsets[v + 1]):
                degree += graph.weights[i]
            if degree < best:
                best = degree
                lightest = v
        if lightest >= 0:
            for v in range(n):
                side[v] = group[v] == lightest
        if best == 0 or len(graph) == 2:
            return best, side^
        var label, count = _heavy_labels(graph, best)
        if count == 1:
            return best, side^
        graph = graph.contract(label, count)
        for v in range(n):
            group[v] = label[group[v]]


def global_min_cut(n: Int, edges: List[WeightedEdge]) raises -> GlobalCut:
    """Return a minimum-weight nontrivial cut of an undirected multigraph.

    Borrow edges with endpoints in [0,n) and nonnegative weights, n >= 2.
    Loops contribute nothing and parallel weights add. A disconnected
    graph has a zero cut. Ties are arbitrary but deterministic. Invalid
    input or a minimum above Int64.max raises. O(VE+V^2 log V) worst-case
    time and O(V+E) space, by at most V-1 Fibonacci-heap scans.
    """
    _check_weighted_input[True](n, Span(edges))
    if n < 2:
        raise Error("invalid cut size")
    var best, side = _minimum_cut(n, edges)
    if best > _Weight(Int64.max):
        raise Error("minimum cut overflow")
    return GlobalCut(Int64(best), side^)
