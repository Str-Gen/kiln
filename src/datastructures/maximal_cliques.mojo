"""Nonrecursive Bron–Kerbosch in degeneracy order. See docs/blue1/maximal_cliques.md."""

from .simple_undirected_graph import SimpleUndirectedGraph
from .smallest_last import smallest_last_order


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


@fieldwise_init
struct _Frame(Movable):
    # Candidates left to branch on. The others neighbor the pivot.
    var branch: List[Int]
    # Common neighbors whose cliques were already searched.
    var excluded: List[Int]
    # Candidates at entry, then excluded vertices, with the prefix
    # lengths to restore on leaving.
    var members: List[Int]
    var candidates: Int
    var saved: List[Int]


struct _Subgraph(Movable):
    """Candidate neighbors of the vertices around one outer vertex.

    _level[u] is the depth of the deepest frame with candidate u, or -1.
    The first _length[u] entries of _near[u] contain all its neighbors
    among the candidates that the current frame had at entry.
    """

    var _near: List[List[Int]]
    var _length: List[Int]
    var _level: List[Int]
    var _marked: List[Bool]

    def __init__(out self, n: Int):
        self._near = List[List[Int]](length=n, fill=List[Int]())
        self._length = List[Int](length=n, fill=0)
        self._level = List[Int](length=n, fill=-1)
        self._marked = List[Bool](length=n, fill=False)

    def load(
        mut self, later: List[List[Int]], p: List[Int], x: List[Int]
    ) -> Bool:
        # Every relevant edge is seen from its earlier endpoint. Return
        # False if an excluded vertex neighbors every candidate.
        for u in p:
            self._near[u].clear()
            self._level[u] = 0
        var open = True
        for u in x:
            self._near[u].clear()
            for v in later[u]:
                if self._level[v] == 0:
                    self._near[u].append(v)
            self._length[u] = len(self._near[u])
            open = open and self._length[u] < len(p)
        if open:
            for u in p:
                for v in later[u]:
                    if self._level[v] == 0:
                        self._near[u].append(v)
                        self._near[v].append(u)
            for u in p:
                self._length[u] = len(self._near[u])
        for u in p:
            self._level[u] = -1
        return open

    def enter(
        mut self, depth: Int, var p: List[Int], var x: List[Int]
    ) -> _Frame:
        # Move the neighbors among p to the front of each prefix. Choose
        # the first vertex with most of them as the pivot.
        for u in p:
            self._level[u] = depth
        var members = List[Int](capacity=len(p) + len(x))
        members.extend(Span(p))
        members.extend(Span(x))
        var saved = List[Int](capacity=len(members))
        var best = -1
        var pivot = -1
        for u in members:
            ref row = self._near[u]
            var count = 0
            for i in range(self._length[u]):
                if self._level[row[i]] == depth:
                    if i != count:
                        row.swap_elements(i, count)
                    count += 1
            saved.append(self._length[u])
            self._length[u] = count
            if count > best:
                best = count
                pivot = u
        for i in range(best):
            self._marked[self._near[pivot][i]] = True
        var branch = List[Int]()
        for u in p:
            if self._marked[u]:
                self._marked[u] = False
            else:
                branch.append(u)
        return _Frame(branch^, x^, members^, len(p), saved^)

    def leave(mut self, depth: Int, frame: _Frame):
        for i in range(len(frame.members)):
            self._length[frame.members[i]] = frame.saved[i]
        for i in range(frame.candidates):
            self._level[frame.members[i]] = depth - 1

    def descend(
        mut self, depth: Int, mut frame: _Frame, v: Int
    ) -> Tuple[List[Int], List[Int]]:
        # Common neighbors after adding v. Later siblings exclude v.
        var p = List[Int]()
        for i in range(self._length[v]):
            var u = self._near[v][i]
            if self._level[u] == depth:
                p.append(u)
        var x = List[Int]()
        for u in frame.excluded:
            for i in range(self._length[u]):
                if self._near[u][i] == v:
                    x.append(u)
                    break
        self._level[v] = -1
        frame.excluded.append(v)
        return p^, x^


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
    For degeneracy d and maximum degree D, S states take
    O(1+V+E(d+1)+S(d+1)(D+1)) time plus callbacks and O(1+V+E+(d+1)D)
    space. A complete search takes O(1+V+E+d*V*3^(d/3)). Exhaustion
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
    # Peel minimum degrees. Each vertex has at most d later neighbors, and
    # each clique is found only from its first vertex in this order.
    var peeled = smallest_last_order(g).order.copy()
    peeled.reverse()
    var rank = List[Int](length=n, fill=0)
    for i in range(n):
        rank[peeled[i]] = i
    var later = List[List[Int]](capacity=n)
    for u in range(n):
        var row = List[Int]()
        for v in g.neighbors(u):
            if rank[v] > rank[u]:
                row.append(v)
        later.append(row^)
    var around = _Subgraph(n)
    var stack = List[_Frame]()
    var path = List[Int]()
    var states = 1
    var reported = 0
    for root in peeled:
        var earlier = List[Int]()
        for v in g.neighbors(root):
            if rank[v] < rank[root]:
                earlier.append(v)
        if not around.load(later, later[root], earlier):
            continue
        if states == max_states:
            return Result(Status.exhausted, states, reported)
        states += 1
        path.append(root)
        if later[root]:
            stack.append(around.enter(0, later[root].copy(), earlier^))
        else:
            reported += 1
            if not visit(path):
                return Result(Status.cancelled, states, reported)
        while stack:
            var depth = len(stack) - 1
            if not stack[depth].branch:
                around.leave(depth, stack.pop())
                if stack:
                    _ = path.pop()
                continue
            if states == max_states:
                return Result(Status.exhausted, states, reported)
            states += 1
            var u = stack[depth].branch.pop()
            var p, x = around.descend(depth, stack[depth], u)
            path.append(u)
            if p:
                stack.append(around.enter(depth + 1, p^, x^))
                continue
            if not x:
                reported += 1
                if not visit(path):
                    return Result(Status.cancelled, states, reported)
            _ = path.pop()
        _ = path.pop()
    return Result(Status.complete, states, reported)
