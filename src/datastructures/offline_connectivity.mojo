"""Offline dynamic connectivity over a multiset of undirected edges."""

from std.sys import size_of
from .lexicographic_index import CompositeKey
from .ordered_map import OrderedMap


enum ConnectivityOp(Equatable, ImplicitlyCopyable, Writable):
    """Add or remove one undirected copy, or inspect a pair."""

    case add
    case remove
    case query

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct ConnectivityEvent(ImplicitlyCopyable):
    """One event in input order. Vertex IDs are checked by offline_connectivity.
    """

    var kind: ConnectivityOp
    var u: Int
    var v: Int


@fieldwise_init
struct ConnectivityAnswer(ImplicitlyCopyable):
    """Query result at zero-based event time. Sizes follow argument order."""

    var time: Int
    var connected: Bool
    var size_u: Int
    var size_v: Int
    var component_count: Int


@fieldwise_init
struct _Lifetime(ImplicitlyCopyable):
    var u: Int
    var v: Int
    var begin: Int
    var end: Int


def _lifetimes(
    events: List[ConnectivityEvent],
    additions: Int,
    queries: Int,
    mut times: List[Int],
) raises -> List[_Lifetime]:
    comptime Key = CompositeKey[Int, Int]
    # Store (interval index, positive multiplicity) only for live pairs.
    var active = OrderedMap[Key, Tuple[Int, Int]]()
    var spans = List[_Lifetime](capacity=additions)
    for i in range(len(events)):
        var event = events[i]
        if event.kind == ConnectivityOp.query:
            times.append(i)
            continue
        var key = Key(min(event.u, event.v), max(event.u, event.v))
        if case .some(state) = active.get(key):
            var index = state[0]
            var count = state[1]
            if event.kind == ConnectivityOp.add:
                _ = active.insert_or_assign(key^, (index, count + 1))
            elif count > 1:
                _ = active.insert_or_assign(key^, (index, count - 1))
            else:
                spans[index].end = len(times)
                _ = active.remove(key)
        elif event.kind == ConnectivityOp.add:
            _ = active.insert_or_assign(key^, (len(spans), 1))
            spans.append(_Lifetime(event.u, event.v, len(times), queries))
        else:
            raise Error("removing an inactive edge")
    return spans^


# Queries plus lifetimes that one undo forest handles without contraction.
comptime _FOREST_LIMIT = 8192


def _time_tree(
    spans: List[_Lifetime], begin: Int, end: Int, base: Int
) -> List[List[Int]]:
    # Cover the part of each lifetime inside [begin,end) by aligned nodes.
    var tree = List[List[Int]](length=2 * base, fill=List[Int]())
    for i in range(len(spans)):
        var edge = spans[i]
        if edge.u == edge.v:
            continue
        var lo = base + max(edge.begin, begin) - begin
        var hi = base + min(edge.end, end) - begin
        while lo < hi:
            if lo % 2:
                tree[lo].append(i)
                lo += 1
            if hi % 2:
                hi -= 1
                tree[hi].append(i)
            lo //= 2
            hi //= 2
    return tree^


struct _UndoForest(Movable):
    """Union by vertex count with undo. Sum given sizes per component.

    Finds are logarithmic in the vertices here, not in the given sizes.
    """

    var _parent: List[Int]
    var _count: List[Int]
    var _size: List[Int]
    var _joined: List[Int]

    def __init__(out self, sizes: List[Int]):
        self._parent = List[Int](length=len(sizes), fill=-1)
        self._count = List[Int](length=len(sizes), fill=1)
        self._size = sizes.copy()
        self._joined = List[Int]()

    def find(self, var v: Int) -> Int:
        while self._parent[v] >= 0:
            v = self._parent[v]
        return v

    def join(mut self, u: Int, v: Int):
        var a = self.find(u)
        var b = self.find(v)
        if a == b:
            return
        if self._count[a] < self._count[b]:
            a, b = b, a
        self._parent[b] = a
        self._count[a] += self._count[b]
        self._size[a] += self._size[b]
        self._joined.append(b)

    def undo(mut self, joins: Int):
        while len(self._joined) > joins:
            var b = self._joined.pop()
            var a = self._parent[b]
            self._parent[b] = -1
            self._count[a] -= self._count[b]
            self._size[a] -= self._size[b]


def _visit(
    node: Int,
    tree: List[List[Int]],
    part: _Segment,
    times: List[Int],
    mut sets: _UndoForest,
    mut answers: List[ConnectivityAnswer],
):
    # Recursion is at most logarithmic in the queries of one part.
    var joins = len(sets._joined)
    for i in tree[node]:
        sets.join(part._edges[i].u, part._edges[i].v)
    var base = len(tree) // 2
    var query = node - base
    if node < base:
        _visit(node * 2, tree, part, times, sets, answers)
        _visit(node * 2 + 1, tree, part, times, sets, answers)
    elif query < part._end - part._begin:
        var u = sets.find(part._pairs[query][0])
        var v = sets.find(part._pairs[query][1])
        var components = len(part._sizes) - len(sets._joined)
        answers.append(
            ConnectivityAnswer(
                times[part._begin + query],
                u == v,
                sets._size[u],
                sets._size[v],
                part._outside + components,
            )
        )
    sets.undo(joins)


struct _Segment(Movable):
    """The graph during queries [begin,end), contracted to what can matter.

    Vertices are components joined during the whole segment. Keep only those
    with a query or an edge that starts or stops inside. The others count
    as _outside and never change here.
    """

    var _begin: Int
    var _end: Int
    var _edges: List[_Lifetime]
    var _pairs: List[Tuple[Int, Int]]
    var _sizes: List[Int]
    var _outside: Int

    def __init__(
        out self,
        begin: Int,
        end: Int,
        var edges: List[_Lifetime],
        var pairs: List[Tuple[Int, Int]],
        var sizes: List[Int],
        outside: Int,
    ):
        self._begin = begin
        self._end = end
        self._edges = edges^
        self._pairs = pairs^
        self._sizes = sizes^
        self._outside = outside

    def restrict(self, begin: Int, end: Int) -> Self:
        # Linear in this segment. Join edges that cover the new range.
        var n = len(self._sizes)
        var head = List[Int](length=n, fill=-1)
        var following = List[Int]()
        var target = List[Int]()
        for e in self._edges:
            if e.begin <= begin and end <= e.end:
                target.append(e.v)
                following.append(head[e.u])
                head[e.u] = len(target) - 1
                target.append(e.u)
                following.append(head[e.v])
                head[e.v] = len(target) - 1
        var group = List[Int](length=n, fill=-1)
        var totals = List[Int]()
        var pending = List[Int]()
        for root in range(n):
            if group[root] >= 0:
                continue
            var total = 0
            group[root] = len(totals)
            pending.append(root)
            while pending:
                var u = pending.pop()
                total += self._sizes[u]
                var i = head[u]
                while i >= 0:
                    var v = target[i]
                    if group[v] < 0:
                        group[v] = len(totals)
                        pending.append(v)
                    i = following[i]
            totals.append(total)

        # Renumber the components that later steps can still distinguish.
        var label = List[Int](length=len(totals), fill=-1)
        var sizes = List[Int]()

        def renamed(
            v: Int,
        ) {imm group, imm totals, mut label, mut sizes} -> Int:
            var g = group[v]
            if label[g] < 0:
                label[g] = len(sizes)
                sizes.append(totals[g])
            return label[g]

        var pairs = List[Tuple[Int, Int]](capacity=end - begin)
        for i in range(begin - self._begin, end - self._begin):
            var u = renamed(self._pairs[i][0])
            pairs.append((u, renamed(self._pairs[i][1])))
        var edges = List[_Lifetime]()
        for e in self._edges:
            var covers = e.begin <= begin and end <= e.end
            if covers or e.end <= begin or end <= e.begin:
                continue
            if group[e.u] != group[e.v]:
                var u = renamed(e.u)
                edges.append(_Lifetime(u, renamed(e.v), e.begin, e.end))
        var outside = self._outside + len(totals) - len(sizes)
        return Self(begin, end, edges^, pairs^, sizes^, outside)


def _answer[
    cutoff: Int
](var part: _Segment, times: List[Int], mut answers: List[ConnectivityAnswer]):
    # Halve the queries, answering the left part first. Waiting segments
    # are disjoint and already contracted, so together they stay linear.
    # The undo forest is faster on small parts. Its extra logarithm is
    # bounded by the cutoff, so it does not affect the total bound.
    var stack = List[_Segment]()
    if part._end - part._begin + len(part._edges) > cutoff:
        # Join edges alive throughout. A single query leaves none to undo.
        stack.append(part.restrict(part._begin, part._end))
    else:
        stack.append(part^)
    while stack:
        var part = stack.pop()
        var begin = part._begin
        var end = part._end
        if end - begin == 1 or end - begin + len(part._edges) <= cutoff:
            var base = 1
            while base < end - begin:
                base *= 2
            var tree = _time_tree(part._edges, begin, end, base)
            var sets = _UndoForest(part._sizes)
            _visit(1, tree, part, times, sets, answers)
            continue
        var middle = begin + (end - begin) // 2
        stack.append(part.restrict(middle, end))
        stack.append(part.restrict(begin, middle))


def _offline_connectivity[
    cutoff: Int
](n: Int, events: List[ConnectivityEvent]) raises -> List[ConnectivityAnswer]:
    if n < 0 or n > Int.max // (3 * size_of[Int]()):
        raise Error("invalid connectivity vertex count")
    var queries = 0
    var additions = 0
    for e in events:
        if e.u < 0 or e.u >= n or e.v < 0 or e.v >= n:
            raise Error("connectivity endpoint out of bounds")
        if e.kind == ConnectivityOp.query:
            queries += 1
        elif e.kind == ConnectivityOp.add:
            additions += 1
    if (
        queries > Int.max // size_of[ConnectivityAnswer]()
        or additions > Int.max // size_of[_Lifetime]() // 2
    ):
        raise Error("connectivity log is too large")
    var times = List[Int](capacity=queries)
    var spans = _lifetimes(events, additions, queries, times)
    var answers = List[ConnectivityAnswer](capacity=queries)
    if not queries:
        return answers^
    var pairs = List[Tuple[Int, Int]](capacity=queries)
    for t in times:
        pairs.append((events[t].u, events[t].v))
    var whole = _Segment(
        0, queries, spans^, pairs^, List[Int](length=n, fill=1), 0
    )
    _answer[cutoff](whole^, times, answers)
    return answers^


def offline_connectivity(
    n: Int, events: List[ConnectivityEvent]
) raises -> List[ConnectivityAnswer]:
    """Answer undirected queries in order, starting with n isolated vertices.

    Borrow the log. Reject invalid sizes, IDs or unpaired removals without
    publishing any answers. Empty logs succeed. For T events use at most
    O(n+T log(T+2)+1) time and O(n+T+1) space.
    See docs/blue1/offline_connectivity.md for tighter bounds.
    """
    return _offline_connectivity[_FOREST_LIMIT](n, events)
