"""Offline dynamic connectivity over a multiset of undirected edges."""

from std.sys import size_of
from .lexicographic_index import CompositeKey
from .ordered_map import OrderedMap
from .rollback_disjoint_set import RollbackDisjointSet, _check_rollback_size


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


def _time_tree(spans: List[_Lifetime], base: Int) -> List[List[Int]]:
    var tree = List[List[Int]](length=2 * base, fill=List[Int]())
    for i in range(len(spans)):
        var edge = spans[i]
        if edge.u == edge.v:
            continue
        var lo = base + edge.begin
        var hi = base + edge.end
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


def _visit(
    node: Int,
    tree: List[List[Int]],
    spans: List[_Lifetime],
    events: List[ConnectivityEvent],
    times: List[Int],
    mut sets: RollbackDisjointSet,
    mut answers: List[ConnectivityAnswer],
) raises:
    var snapshot = sets.snapshot()
    for i in tree[node]:
        _ = sets.merge(spans[i].u, spans[i].v)
    var base = len(tree) // 2
    if node < base:
        _visit(node * 2, tree, spans, events, times, sets, answers)
        _visit(node * 2 + 1, tree, spans, events, times, sets, answers)
    elif node - base < len(times):
        var t = times[node - base]
        var e = events[t]
        answers.append(
            ConnectivityAnswer(
                t,
                sets.same(e.u, e.v),
                sets.size(e.u),
                sets.size(e.v),
                sets.component_count(),
            )
        )
    sets.rollback(snapshot)


def offline_connectivity(
    n: Int, events: List[ConnectivityEvent]
) raises -> List[ConnectivityAnswer]:
    """Answer undirected queries in order, starting with n isolated vertices.

    Borrow the log. Reject invalid sizes, IDs or unpaired removals without
    publishing any answers. Empty logs succeed. For T events use at most
    O(n+T log(T+2) log(n+2)+1) time and O(n+T log(T+2)+1) space.
    See docs/blue1/offline_connectivity.md for tighter bounds.
    """
    _check_rollback_size(n)
    var queries = 0
    var additions = 0
    for e in events:
        if e.u < 0 or e.u >= n or e.v < 0 or e.v >= n:
            raise Error("connectivity endpoint out of bounds")
        if e.kind == ConnectivityOp.query:
            queries += 1
        elif e.kind == ConnectivityOp.add:
            additions += 1
    # At most 4Q tree rows, Q answers and A lifetime records. The
    # doubling capacity of any row is below 2A Ints for A >= 1.
    if (
        queries > Int.max // size_of[List[Int]]() // 4
        or additions > Int.max // size_of[_Lifetime]()
    ):
        raise Error("connectivity log is too large")
    var times = List[Int](capacity=queries)
    var spans = _lifetimes(events, additions, queries, times)
    var answers = List[ConnectivityAnswer](capacity=queries)
    if queries:
        var base = 1
        while base < queries:
            base *= 2
        var tree = _time_tree(spans, base)
        var sets = RollbackDisjointSet(n)
        _visit(1, tree, spans, events, times, sets, answers)
    return answers^
