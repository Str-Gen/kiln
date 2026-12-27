"""Exact weighted modularity and deterministic Louvain clustering."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.sys import size_of
from .weighted_graph_algorithms import WeightedEdge


comptime _Score = SIMD[DType.int128, 1]


enum CommunityError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid graph, partition or optimization budget."""

    case invalid_size
    case invalid_vertex
    case negative_weight
    case weight_overflow
    case invalid_partition
    case invalid_budget


def _vertex(v: Int, n: Int) raises CommunityError:
    if v < 0 or v >= n:
        raise CommunityError.invalid_vertex


def _check_groups(labels: ImmSpan[Int, _], n: Int) raises CommunityError:
    if len(labels) != n:
        raise CommunityError.invalid_partition
    for group in labels:
        if group < 0 or group >= n:
            raise CommunityError.invalid_partition


@fieldwise_init
struct _Arc(ImplicitlyCopyable):
    var to: Int
    var weight: Int64


struct _Network(Movable):
    # Edges contain loops once. Incidence rows omit loops because
    # their internal weight never changes in a move.
    var edges: List[WeightedEdge]
    var starts: List[Int]
    var arcs: List[_Arc]
    var degree: List[Int64]
    var mass: Int64

    def __init__(
        out self, n: Int, edges: ImmSpan[WeightedEdge, _]
    ) raises CommunityError:
        if n < 0 or n > Int.max // 64 or len(edges) > Int.max // 64:
            raise CommunityError.invalid_size
        self.degree = List[Int64](length=n, fill=0)
        self.starts = List[Int](length=n + 1, fill=0)
        self.mass = 0
        self.edges = List[WeightedEdge](capacity=len(edges))
        for edge in edges:
            var u = edge.source
            var v = edge.destination
            var w = edge.weight
            _vertex(u, n)
            _vertex(v, n)
            if w < 0:
                raise CommunityError.negative_weight
            if w == 0:
                continue
            if w > Int64.max // 2 - self.mass:
                raise CommunityError.weight_overflow
            self.mass += w
            self.edges.append(edge.copy())
            self.degree[u] += w
            self.degree[v] += w
            if u != v:
                self.starts[u + 1] += 1
                self.starts[v + 1] += 1
        for i in range(n):
            self.starts[i + 1] += self.starts[i]
        self.arcs = List[_Arc](length=self.starts[n], fill=_Arc(0, 0))
        var cursor = self.starts.copy()
        for edge in self.edges:
            var u = edge.source
            var v = edge.destination
            if u != v:
                self.arcs[cursor[u]] = _Arc(v, edge.weight)
                self.arcs[cursor[v]] = _Arc(u, edge.weight)
                cursor[u] += 1
                cursor[v] += 1

    def ratio(self, score: _Score) -> Float64:
        if self.mass == 0:
            return 0
        var degree = _Score(2 * self.mass)
        return Float64(score) / Float64(degree * degree)

    def totals(self, labels: ImmSpan[Int, _]) -> List[Int64]:
        var outbuf = List[Int64](length=len(labels), fill=0)
        for i in range(len(labels)):
            outbuf[labels[i]] += self.degree[i]
        return outbuf^

    def score(self, labels: ImmSpan[Int, _], totals: List[Int64]) -> _Score:
        var internal = Int64(0)
        for edge in self.edges:
            if labels[edge.source] == labels[edge.destination]:
                internal += edge.weight
        var result = _Score(internal * 2) * _Score(self.mass * 2)
        for total in totals:
            result -= _Score(total) * _Score(total)
        return result


struct CommunityGraph(ImplicitlyCopyable):
    """Immutable undirected snapshot with dense vertices in [0,n).

    Keep parallel edges and self-loops, omitting zero weights. Each
    endpoint contributes its weight, twice for a loop. Construction
    takes O(n+m) time and storage. O(1) copies share private storage.
    """

    var _network: ArcPointer[_Network]

    def __init__(
        out self, n: Int, edges: ImmSpan[WeightedEdge, _]
    ) raises CommunityError:
        """Require nonnegative weights summing to at most Int64.max//2."""
        self._network = ArcPointer(_Network(n, edges))

    def vertex_count(self) -> Int:
        """Return the number of vertices including isolates."""
        return len(self._network[].degree)

    def edge_count(self) -> Int:
        """Return the number of positive-weight edges."""
        return len(self._network[].edges)

    def total_weight(self) -> Int64:
        """Return the sum of edge weights with loops counted once."""
        return self._network[].mass

    def strength(self, v: Int) raises CommunityError -> Int64:
        """Return the weighted degree of vertex v in O(1)."""
        _vertex(v, self.vertex_count())
        return self._network[].degree[v]

    def edges(
        self,
    ) -> ImmSpan[WeightedEdge, origin_of(self._network[].edges[0])]:
        """Borrow positive-weight records in input order."""
        return self._network[].edges[:]

    def modularity(
        self, labels: ImmSpan[Int, _]
    ) raises CommunityError -> Float64:
        """Score n labels in [0,n) in O(n+m) time with O(n) scratch.

        The exact integer numerator is converted once. The empty
        graph and any partition of a zero-weight graph score zero.
        """
        _check_groups(labels, self.vertex_count())
        var totals = self._network[].totals(labels)
        return self._network[].ratio(self._network[].score(labels, totals))


@fieldwise_init
struct CommunityContraction(Copyable, Movable):
    """Coarse graph and the original vertex to coarse vertex map."""

    var graph: CommunityGraph
    var _mapping: List[Int]

    def mapping(self) -> ImmSpan[Int, origin_of(self._mapping[0])]:
        """Borrow dense IDs assigned in first occurrence order."""
        return self._mapping[:]

    def expand(
        self, labels: ImmSpan[Int, _]
    ) raises CommunityError -> List[Int]:
        """Lift a coarse partition to the original vertices in O(n)."""
        _check_groups(labels, self.graph.vertex_count())
        var result = List[Int](capacity=len(self._mapping))
        for k in self._mapping:
            if k < 0 or k >= len(labels):
                raise CommunityError.invalid_partition
            result.append(labels[k])
        return result^


def _compress(labels: List[Int]) -> Tuple[List[Int], Int]:
    var index = List[Int](length=len(labels), fill=-1)
    var result = List[Int](capacity=len(labels))
    var count = 0
    for x in labels:
        if index[x] < 0:
            index[x] = count
            count += 1
        result.append(index[x])
    return (result^, count)


def _gain(
    twice_mass: Int64,
    degree: Int64,
    total_old: Int64,
    total_new: Int64,
    links_old: Int64,
    links_new: Int64,
) -> _Score:
    # The moved vertex leaves total_old and joins total_new. Loops
    # change neither internal mass nor links. Both products are wide.
    return 2 * (
        _Score(twice_mass) * _Score(links_new - links_old)
        + _Score(degree) * _Score(total_old - degree - total_new)
    )


struct CommunityPartition(Copyable, Movable):
    """Mutable vertex labels with cached exact score and group strengths.

    O(n+m) to construct. O(n) storage beyond the shared graph.
    Copies own independent assignments. End views before moving a
    vertex, moving the partition or dropping it.
    """

    var _graph: CommunityGraph
    var _labels: List[Int]
    var _totals: List[Int64]
    var _score: _Score

    def __init__(
        out self, graph: CommunityGraph, labels: ImmSpan[Int, _]
    ) raises CommunityError:
        """Copy one community ID in [0,n) per vertex. Gaps are valid."""
        _check_groups(labels, graph.vertex_count())
        self._graph = graph
        self._labels = List[Int](capacity=len(labels))
        for x in labels:
            self._labels.append(x)
        self._totals = graph._network[].totals(labels)
        self._score = graph._network[].score(labels, self._totals)

    def labels(self) -> ImmSpan[Int, origin_of(self._labels[0])]:
        """Borrow the current assignment in vertex order."""
        return self._labels[:]

    def quality(self) -> Float64:
        """Return the current Newman–Girvan modularity in O(1)."""
        return self._graph._network[].ratio(self._score)

    def _trial(self, v: Int, destination: Int) raises CommunityError -> _Score:
        _vertex(v, len(self._labels))
        if destination < 0 or destination >= len(self._labels):
            raise CommunityError.invalid_partition
        var old = self._labels[v]
        if destination == old:
            return 0
        ref g = self._graph._network[]
        var before = Int64(0)
        var after = Int64(0)
        for i in range(g.starts[v], g.starts[v + 1]):
            var a = g.arcs[i]
            var target = self._labels[a.to]
            if target == old:
                before += a.weight
            elif target == destination:
                after += a.weight
        return _gain(
            2 * g.mass,
            g.degree[v],
            self._totals[old],
            self._totals[destination],
            before,
            after,
        )

    def move_gain(
        self, v: Int, destination: Int
    ) raises CommunityError -> Float64:
        """Return the signed change without applying it. O(1+degree)."""
        return self._graph._network[].ratio(self._trial(v, destination))

    def _apply(mut self, v: Int, destination: Int, change: _Score):
        var old = self._labels[v]
        var degree = self._graph._network[].degree[v]
        self._totals[old] -= degree
        self._totals[destination] += degree
        self._labels[v] = destination
        self._score += change

    def move(
        mut self, v: Int, destination: Int
    ) raises CommunityError -> Float64:
        """Apply any valid move and return its signed gain. O(1+degree)."""
        var change = self._trial(v, destination)
        self._apply(v, destination, change)
        return self._graph._network[].ratio(change)

    def contract(self) raises CommunityError -> CommunityContraction:
        """Collapse groups and merge all weights per undirected pair.

        O(n+m) time and storage with dense community indices.
        Keep internal edges as loops and retain isolated groups.
        """
        var mapping, count = _compress(self._labels)
        var graph = self._coarsen(mapping, count)
        return CommunityContraction(graph, mapping^)

    def _coarsen(
        self, mapping: List[Int], count: Int
    ) raises CommunityError -> CommunityGraph:
        # Bucket by the smaller endpoint. Within one bucket a dense
        # table maps each larger endpoint to its accumulated edge.
        var input = self._graph.edges()
        var head = List[Int](length=count, fill=-1)
        var previous = List[Int](length=len(input), fill=-1)
        for i in range(len(input)):
            var a = min(mapping[input[i].source], mapping[input[i].destination])
            previous[i] = head[a]
            head[a] = i
        var position = List[Int](length=count, fill=-1)
        var edges = List[WeightedEdge](capacity=min(len(input), count * 2))
        for a in range(count):
            var begin = len(edges)
            var i = head[a]
            while i >= 0:
                var b = max(
                    mapping[input[i].source], mapping[input[i].destination]
                )
                var j = position[b]
                if j < begin:
                    position[b] = len(edges)
                    edges.append(WeightedEdge(a, b, input[i].weight))
                else:
                    edges[j].weight += input[i].weight
                i = previous[i]
        return CommunityGraph(count, edges)

    def _sweep(mut self, mut links: List[Int64], mut touched: List[Int]) -> Int:
        var graph = self._graph
        ref g = graph._network[]
        var moves = 0
        for v in range(len(self._labels)):
            var old = self._labels[v]
            touched.clear()
            for i in range(g.starts[v], g.starts[v + 1]):
                var a = g.arcs[i]
                var c = self._labels[a.to]
                if links[c] == 0:
                    touched.append(c)
                links[c] += a.weight
            var best = old
            var gain = _Score(0)
            var before = links[old]
            for c in touched:
                if c != old:
                    var delta = _gain(
                        2 * g.mass,
                        g.degree[v],
                        self._totals[old],
                        self._totals[c],
                        before,
                        links[c],
                    )
                    if delta > gain or (
                        delta == gain and delta > 0 and c < best
                    ):
                        best = c
                        gain = delta
                links[c] = 0
            if best != old:
                self._apply(v, best, gain)
                moves += 1
        return moves


enum LouvainStatus(Equatable, ImplicitlyCopyable, Writable):
    """Reason the multilevel optimization stopped."""

    case stable
    case pass_limit
    case level_limit


@fieldwise_init
struct LouvainResult(Copyable, Movable):
    """Owned partition and search statistics.

    Labels are dense in first vertex order. The trace starts with
    the singleton score and records each full sweep. A budget exit
    still returns a valid partition of the original graph.
    """

    var labels: List[Int]
    var count: Int
    var quality: Float64
    var trace: List[Float64]
    var levels: Int
    var passes: Int
    var moves: Int
    var status: LouvainStatus


def _identity(n: Int) -> List[Int]:
    var result = List[Int](capacity=n)
    for i in range(n):
        result.append(i)
    return result^


def louvain_clustering(
    graph: CommunityGraph, *, max_passes: Int = 64, max_levels: Int = 32
) raises CommunityError -> LouvainResult:
    """Improve modularity from singletons with deterministic local moves.

    Visit vertices in ID order, consider occupied neighbor groups,
    require a strict gain and break positive ties by smaller label.
    After a stable sweep contract the partition and repeat. Both
    positive budgets are global. Stability does not certify optimality.

    O((n+m+1)*passes+n) time and O(n+m+passes+1)
    storage. See docs/community.md.
    """
    # Bound the move counter and allow geometric growth of the trace.
    if (
        max_passes < 1
        or max_levels < 1
        or max_passes > Int.max // max(1, graph.vertex_count())
        or max_passes >= Int.max // (2 * size_of[Float64]())
    ):
        raise CommunityError.invalid_budget
    var labels = _identity(graph.vertex_count())
    var trace = List[Float64]()
    var count = len(labels)
    if graph.total_weight() == 0:
        trace.append(0)
        return LouvainResult(
            labels^, count, 0, trace^, 0, 0, 0, LouvainStatus.stable
        )
    var current = graph
    var passes = 0
    var levels = 0
    var moves = 0
    var status = LouvainStatus.stable
    var quality = Float64(0)
    while True:
        levels += 1
        var n = current.vertex_count()
        var ids = _identity(n)
        var groups = CommunityPartition(current, ids)
        if levels == 1:
            trace.append(groups.quality())
        var links = List[Int64](length=n, fill=0)
        var touched = List[Int]()
        var changed = False
        while passes < max_passes:
            var applied = groups._sweep(links, touched)
            passes += 1
            moves += applied
            quality = groups.quality()
            trace.append(quality)
            changed = applied > 0
            if not changed:
                break
        var mapping, k = _compress(groups._labels)
        for i in range(len(labels)):
            labels[i] = mapping[labels[i]]
        count = k
        if k == 1 or k == n:
            break
        if changed or passes == max_passes:
            status = LouvainStatus.pass_limit
            break
        if levels == max_levels:
            status = LouvainStatus.level_limit
            break
        current = groups._coarsen(mapping, k)
    return LouvainResult(
        labels^, count, quality, trace^, levels, passes, moves, status
    )
