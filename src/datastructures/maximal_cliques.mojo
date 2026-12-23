"""Nonrecursive pivoted Bron–Kerbosch. See docs/blue1/maximal_cliques.md."""

from std.sys import size_of
from .simple_undirected_graph import SimpleUndirectedGraph


enum CliqueSearchStatus(Equatable, ImplicitlyCopyable, Writable):
    """Only complete certifies that all maximal cliques were reported."""

    case complete
    case cancelled
    case exhausted

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct CliqueSearchResult(ImplicitlyCopyable):
    """Search outcome, states entered and callback count, all O(1)."""

    var status: CliqueSearchStatus
    var states: Int
    var reported: Int


struct _CliqueFrame(Movable):
    """Common neighbors split into remaining and excluded vertices."""

    var candidates: List[Int]
    var excluded: List[Int]
    var stop: Int

    def __init__(
        out self,
        g: SimpleUndirectedGraph,
        var p: List[Int],
        var x: List[Int],
        mut marked: List[Bool],
    ) raises:
        # A nonempty P guarantees a pivot. Maximize its neighbors in P
        # to minimize the immediate branch count, breaking ties by order.
        for u in p:
            marked[u] = True
        var best = -1
        var pivot = p[0]
        for i in range(len(p) + len(x)):
            var u = p[i] if i < len(p) else x[i - len(p)]
            var count = 0
            for v in g.neighbors(u):
                count += Int(marked[v])
            if count > best:
                best = count
                pivot = u
        for u in p:
            marked[u] = False

        # The suffix P minus N(pivot) is exactly the set to branch on.
        for v in g.neighbors(pivot):
            marked[v] = True
        var stop = 0
        for i in range(len(p)):
            if marked[p[i]]:
                p.swap_elements(i, stop)
                stop += 1
        for v in g.neighbors(pivot):
            marked[v] = False
        self.stop = stop
        self.candidates = p^
        self.excluded = x^

    def descend(
        mut self, g: SimpleUndirectedGraph, mut marked: List[Bool]
    ) raises -> Tuple[Int, List[Int], List[Int]]:
        var u = self.candidates.pop()
        var p = List[Int]()
        var x = List[Int]()
        if g.degree(u) > 0:
            for v in g.neighbors(u):
                marked[v] = True
            for v in self.candidates:
                if marked[v]:
                    p.append(v)
            for v in self.excluded:
                if marked[v]:
                    x.append(v)
            for v in g.neighbors(u):
                marked[v] = False
        # Move u to X for all later siblings. No self-loops, so u
        # cannot be in either of the child's two intersections.
        self.excluded.append(u)
        return (u, p^, x^)


def maximal_cliques(
    g: SimpleUndirectedGraph,
    visit: Some[def(List[Int]) -> Bool],
    *,
    max_states: Int,
) raises -> CliqueSearchResult:
    """Visit nonempty maximal cliques. False cancels, including at the last.

    Borrow g. The visitor borrows the current clique for one call. Copy
    it to retain. Negative budgets and unrepresentable buffers raise.
    Empty completes with zero states. Otherwise the root costs one state.
    At most S=min(max_states,2^V) states, O(1+S*(V+E+1)) search time
    plus callbacks and O(1+V*min(V+1,S)) auxiliary storage. Exhaustion
    leaves any reports valid but makes no completeness guarantee.
    """
    comptime Result = CliqueSearchResult
    comptime Status = CliqueSearchStatus
    if max_states < 0:
        raise Error("negative clique search budget")
    var n = g.vertex_count()
    if n == 0:
        return Result(Status.complete, 0, 0)
    if max_states < 2:
        return Result(Status.exhausted, max_states, 0)
    var limit = min(n, max_states)
    if limit > Int.max // size_of[_CliqueFrame]():
        raise Error("clique frame capacity overflow")
    var stack = List[_CliqueFrame](capacity=limit)
    var path = List[Int](capacity=limit)
    var marked = List[Bool](length=n, fill=False)
    var vertices = List[Int](capacity=n)
    for v in range(n):
        vertices.append(v)
    stack.append(_CliqueFrame(g, vertices^, List[Int](), marked))
    var states = 1
    var reported = 0
    while stack:
        if len(stack[len(stack) - 1].candidates) == stack[len(stack) - 1].stop:
            _ = stack.pop()
            if stack:
                _ = path.pop()
            continue
        if states == max_states:
            return Result(Status.exhausted, states, reported)
        states += 1
        var u, p, x = stack[len(stack) - 1].descend(g, marked)
        path.append(u)
        if p:
            stack.append(_CliqueFrame(g, p^, x^, marked))
            continue
        if not x:
            reported += 1
            if not visit(path):
                return Result(Status.cancelled, states, reported)
        _ = path.pop()
    return Result(Status.complete, states, reported)
