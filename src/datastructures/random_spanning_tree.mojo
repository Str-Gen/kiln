"""Budgeted Wilson walks. See docs/random-spanning-tree.md."""

from std.collections import ImmSpan

from .random_engines import RandomWordEngine
from .undirected_components import UndirectedEdge, _component_labels, _incidence


union SpanningTreeError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid sampling request, bad word position or exhausted word count."""

    case invalid_budget()
    case invalid_graph()
    case invalid_root()
    case disconnected()
    case invalid_word(Int)
    case exhausted(Int)


@fieldwise_init
struct SampledTree(Copyable, Movable):
    """Owned rooted tree. Copy cost and storage are O(V)."""

    var parent: List[Int]
    """Next vertex toward the root, which is its own parent."""

    var parent_edge: List[Int]
    """Input edge ID for each parent link, or −1 at the root."""

    var words_used: Int
    """Total calls to next_word, including rejected choices."""


@fieldwise_init
struct _Replay[origin: ImmOrigin](RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = UInt64.max

    var words: ImmSpan[UInt64, Self.origin]
    var position: Int

    def next_word(mut self) -> UInt64:
        self.position += 1
        return self.words[self.position - 1]


def _pick[
    E: RandomWordEngine
](
    mut source: E, degree: Int, mut used: Int, budget: Int
) raises SpanningTreeError -> Int:
    comptime assert E.min_word < E.max_word, "need at least two possible words"
    if degree == 1:
        return 0
    comptime radix = UInt128(E.max_word) - UInt128(E.min_word) + 1
    var digits = 1
    var size = radix
    while size < UInt128(degree):
        size *= radix
        digits += 1
    var bucket = size // UInt128(degree)
    while True:
        var value = UInt128(0)
        for _ in range(digits):
            if used == budget:
                raise SpanningTreeError.exhausted(used)
            var word = source.next_word()
            if word < E.min_word or word > E.max_word:
                raise SpanningTreeError.invalid_word(used)
            used += 1
            value = value * radix + UInt128(word - E.min_word)
        var choice = value // bucket
        if choice < UInt128(degree):
            return Int(choice)


def random_spanning_tree[
    E: RandomWordEngine
](
    n: Int,
    edges: List[UndirectedEdge],
    root: Int,
    mut source: E,
    *,
    max_words: Int,
) raises SpanningTreeError -> SampledTree:
    """Sample an owned tree using at most max_words caller-supplied draws.

    Require a nonempty connected undirected graph and at least two possible
    source words. Assume independent uniform draws for Wilson sampling.
    Walk by incidence in input order. Forced steps cost no words.
    Borrow edges and mutate only source. A singleton consumes no draws.
    Work is O(1 + V + E + draws), space O(1 + V + E) for constant-cost draws.

    Raises:
        SpanningTreeError: Negative budget, bad graph, bad root or disconnected
            input before any draw. Bad words and exhaustion retain all draws.
    """
    if max_words < 0:
        raise SpanningTreeError.invalid_budget()
    if n <= 0:
        raise SpanningTreeError.invalid_graph()
    if root < 0 or root >= n:
        raise SpanningTreeError.invalid_root()
    var adj: List[List[Int]]
    try:
        adj = _incidence(n, edges)
    except:
        raise SpanningTreeError.invalid_graph()
    if 1 in _component_labels(edges, adj):
        raise SpanningTreeError.disconnected()

    var parent = List[Int](length=n, fill=root)
    var parent_edge = List[Int](length=n, fill=-1)
    var committed = List[Bool](length=n, fill=False)
    committed[root] = True
    var used = 0
    for start in range(n):
        var v = start
        while not committed[v]:
            var index = _pick(source, len(adj[v]), used, max_words)
            var edge = adj[v][index]
            # Each revisit overwrites the earlier exit and bypasses the loop.
            parent_edge[v] = edge
            parent[v] = edges[edge]._other(v)
            v = parent[v]
        v = start
        while not committed[v]:
            committed[v] = True
            v = parent[v]
    return SampledTree(parent^, parent_edge^, used)


def random_spanning_tree(
    n: Int, edges: List[UndirectedEdge], root: Int, words: ImmSpan[UInt64, _]
) raises SpanningTreeError -> SampledTree:
    """Replay a borrowed finite stream without retaining or modifying it.

    Apply the engine overload's validation, costs and failure rules with
    a full UInt64 alphabet and len(words) budget. An empty span permits
    forced steps only. Return an owned tree and the consumed prefix size.
    """
    var stream = _Replay(words, 0)
    return random_spanning_tree(n, edges, root, stream, max_words=len(words))
