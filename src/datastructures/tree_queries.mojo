"""Validated static forests, binary lifting and ordered heavy-light queries.

See docs/tree-queries.md for contracts, invariants and complexity proofs.
"""
from .segment_tree import SegmentTree
from .monoid import Monoid
from std.bit import bit_width
from std.collections import ImmSpan, Span
from std.sys import size_of


struct RootedForest(Copyable, Movable, Sized):
    """Immutable owning parent snapshot with iterative heavy-first preorder.

    Underscore fields are private implementation details. Construction, copy
    and storage are O(n+1). All accessors are read-only and O(1).
    """

    var _parents: List[Int]
    var _depth: List[Int]
    var _root: List[Int]
    var _size: List[Int]
    var _head: List[Int]
    var _position: List[Int]
    var _vertices: List[Int]

    def __init__(out self, parents: List[Int]) raises:
        """Borrow List input with the same contract as the span overload."""
        self = Self(Span(parents))

    def __init__(out self, parents: ImmSpan[Int, _]) raises:
        """Copy parents; -1 denotes a root, other entries must be in [0,n).

        Reject cycles (including self-parenting) and invalid IDs. Empty input
        is a valid empty forest. No recursion or borrowed storage survives.
        """
        var n = len(parents)
        self._parents = List[Int](capacity=n)
        self._depth = List[Int](length=n, fill=0)
        self._root = List[Int](length=n, fill=-1)
        self._size = List[Int](length=n, fill=1)
        self._head = List[Int](length=n, fill=-1)
        self._position = List[Int](length=n, fill=-1)
        self._vertices = List[Int](capacity=n)
        var children = List[List[Int]](capacity=n)
        var stack = List[Int]()
        for _ in range(n):
            children.append(List[Int]())
        for v in range(n):
            var p = parents[v]
            self._parents.append(p)
            if p < -1 or p >= n:
                raise Error("invalid forest parent")
            if p == -1:
                stack.append(v)
                self._root[v] = v
            else:
                children[p].append(v)
        var order = List[Int](capacity=n)
        while len(stack) > 0:
            var v = stack.pop()
            order.append(v)
            for child in children[v]:
                self._depth[child] = self._depth[v] + 1
                self._root[child] = self._root[v]
                stack.append(child)
        if len(order) != n:
            raise Error("forest contains a cycle")
        var heavy = List[Int](length=n, fill=-1)
        for i in range(n - 1, -1, -1):
            var v = order[i]
            var largest = 0
            for child in children[v]:
                self._size[v] += self._size[child]
                if self._size[child] > largest:
                    largest = self._size[child]
                    heavy[v] = child
        # LIFO light children wait until the entire heavy subtree is done.
        for v in range(n - 1, -1, -1):
            if parents[v] == -1:
                stack.append(v)
                self._head[v] = v
        while len(stack) > 0:
            var v = stack.pop()
            self._position[v] = len(self._vertices)
            self._vertices.append(v)
            for i in range(len(children[v]) - 1, -1, -1):
                var child = children[v][i]
                if child != heavy[v]:
                    self._head[child] = child
                    stack.append(child)
            if heavy[v] != -1:
                self._head[heavy[v]] = self._head[v]
                stack.append(heavy[v])

    def __len__(self) -> Int:
        """Vertex count, including zero for an empty forest; O(1)."""
        return len(self._parents)

    def _check(self, vertex: Int) raises:
        if vertex < 0 or vertex >= len(self):
            raise Error("forest vertex out of range")

    def parent(self, vertex: Int) raises -> Int:
        """Parent ID or -1 for roots; invalid IDs raise; O(1)."""
        self._check(vertex)
        return self._parents[vertex]

    def depth(self, vertex: Int) raises -> Int:
        """Edge depth from root; invalid IDs raise; O(1)."""
        self._check(vertex)
        return self._depth[vertex]

    def root(self, vertex: Int) raises -> Int:
        """Component root ID; invalid IDs raise; O(1)."""
        self._check(vertex)
        return self._root[vertex]

    def position(self, vertex: Int) raises -> Int:
        """Heavy-first preorder position; invalid IDs raise; O(1)."""
        self._check(vertex)
        return self._position[vertex]

    def vertex_at(self, position: Int) raises -> Int:
        """Inverse preorder mapping; require position in [0,n); O(1)."""
        self._check(position)
        return self._vertices[position]

    def subtree_range(self, vertex: Int) raises -> Tuple[Int, Int]:
        """Inclusive-vertex subtree as half-open preorder range; O(1).

        Invalid IDs raise. The returned indices remain valid for this snapshot.
        """
        self._check(vertex)
        var start = self._position[vertex]
        return (start, start + self._size[vertex])


struct BinaryLiftingLCA(Copyable, Movable):
    """Static LCA index: O(n log(n+1)+1) build/copy/storage; no recursion.

    LevelAncestor answers ancestor queries, and EulerLCA lca queries, in O(1)
    after an O(n+1) build.
    """

    var _forest: RootedForest
    var _up: List[Int]
    var _levels: Int

    def __init__(out self, parents: List[Int]) raises:
        """Borrow List input with the same contract as the span overload."""
        self = Self(Span(parents))

    def __init__(out self, parents: ImmSpan[Int, _]) raises:
        """Validate/copy parent forest and build jumps; empty input is valid."""
        self._forest = RootedForest(parents)
        var n = len(parents)
        self._levels = 1
        var remaining = n
        while remaining > 1:
            self._levels += 1
            remaining //= 2
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        if n > MAX_INT // size_of[Int]() // self._levels:
            raise Error("binary lifting table is too large")
        self._up = List[Int](length=n * self._levels, fill=-1)
        for v in range(n):
            self._up[v] = parents[v]
        for level in range(1, self._levels):
            for v in range(n):
                var p = self._up[(level - 1) * n + v]
                if p != -1:
                    self._up[level * n + v] = self._up[(level - 1) * n + p]

    def ancestor(self, vertex: Int, distance: Int) raises -> Optional[Int]:
        """Read kth ancestor in O(log(n+1)); zero returns vertex.

        Invalid vertex/negative distance raises; beyond root returns None.
        """
        self._forest._check(vertex)
        if distance < 0:
            raise Error("negative ancestor distance")
        if distance > self._forest._depth[vertex]:
            return None
        var v = vertex
        var k = distance
        var level = 0
        while k > 0:
            if k % 2 == 1:
                v = self._up[level * len(self._forest) + v]
            level += 1
            k //= 2
        return v

    def lca(self, first: Int, second: Int) raises -> Optional[Int]:
        """Read lowest common ancestor in O(log(n+1)); self-pairs return self.

        Invalid IDs raise; distinct components return None. No mutation.
        """
        self._forest._check(first)
        self._forest._check(second)
        if self._forest._root[first] != self._forest._root[second]:
            return None
        var u = first
        var v = second
        if self._forest._depth[u] < self._forest._depth[v]:
            u, v = v, u
        u = self.ancestor(
            u, self._forest._depth[u] - self._forest._depth[v]
        ).value()
        if u == v:
            return u
        for level in range(self._levels - 1, -1, -1):
            var a = self._up[level * len(self._forest) + u]
            var b = self._up[level * len(self._forest) + v]
            if a != b:
                u = a
                v = b
        return self._forest._parents[u]


@fieldwise_init
struct PathRange(Copyable, Movable):
    """Owned nonempty [start,end) preorder range; reverse means descending."""

    var start: Int
    var end: Int
    var reverse: Bool


struct HeavyLightDecomposition(Copyable, Movable):
    """Static O(n+1) owning decomposition; borrow topology through forest()."""

    var _forest: RootedForest

    def __init__(out self, parents: List[Int]) raises:
        """Borrow List input with the same contract as the span overload."""
        self = Self(Span(parents))

    def __init__(out self, parents: ImmSpan[Int, _]) raises:
        """Validate and copy a parent forest in O(n+1); empty input is valid."""
        self._forest = RootedForest(parents)

    def forest(self) -> ref[self._forest] RootedForest:
        """Borrow the topology read-only in O(1).

        End the borrow before moving or destroying the decomposition. Use
        .copy() for an independent snapshot.
        """
        return self._forest

    def subtree_range(self, vertex: Int) raises -> Tuple[Int, Int]:
        """Read half-open subtree range in O(1); invalid vertex raises."""
        return self._forest.subtree_range(vertex)

    def position(self, vertex: Int) raises -> Int:
        """Read vertex's preorder position in O(1); invalid vertex raises."""
        return self._forest.position(vertex)

    def lca(self, first: Int, second: Int) raises -> Optional[Int]:
        """Read lowest common ancestor in O(log(n+1)); self-pairs return self.

        Invalid IDs raise; distinct components return None. No mutation.
        """
        self._forest._check(first)
        self._forest._check(second)
        if self._forest._root[first] != self._forest._root[second]:
            return None
        var u = first
        var v = second
        # Leave the chain with the deeper head. A root path has O(log n).
        while self._forest._head[u] != self._forest._head[v]:
            var hu = self._forest._head[u]
            var hv = self._forest._head[v]
            if self._forest._depth[hu] >= self._forest._depth[hv]:
                u = self._forest._parents[hu]
            else:
                v = self._forest._parents[hv]
        return u if self._forest._depth[u] <= self._forest._depth[v] else v

    def _require_path(self, first: Int, second: Int) raises:
        self._forest._check(first)
        self._forest._check(second)
        if self._forest._root[first] != self._forest._root[second]:
            raise Error("path endpoints are disconnected")

    def path_ranges(self, first: Int, second: Int) raises -> List[PathRange]:
        """Owned ordered ranges from first to second, including both endpoints.

        O(log(n+1)) time/output space. Invalid IDs or disconnected pairs raise.
        Self-paths contain one vertex. No mutation; returned snapshots persist.
        """
        self._require_path(first, second)
        var u = first
        var v = second
        var prefix = List[PathRange]()
        var suffix = List[PathRange]()
        while self._forest._head[u] != self._forest._head[v]:
            var hu = self._forest._head[u]
            var hv = self._forest._head[v]
            if self._forest._depth[hu] >= self._forest._depth[hv]:
                prefix.append(
                    PathRange(
                        self._forest._position[hu],
                        self._forest._position[u] + 1,
                        True,
                    )
                )
                u = self._forest._parents[hu]
            else:
                suffix.append(
                    PathRange(
                        self._forest._position[hv],
                        self._forest._position[v] + 1,
                        False,
                    )
                )
                v = self._forest._parents[hv]
        var pu = self._forest._position[u]
        var pv = self._forest._position[v]
        prefix.append(PathRange(min(pu, pv), max(pu, pv) + 1, pu > pv))
        while len(suffix) > 0:
            prefix.append(suffix.pop())
        return prefix^


@fieldwise_init
struct _PathLink(Copyable, Movable):
    # Neighbors in the search tree of one heavy path, as positions or -1.
    var parent: Int
    var left: Int
    var right: Int
    var level: Int


def _path_trees(forest: RootedForest) -> List[_PathLink]:
    """Build one search tree on the positions of each heavy path in O(n+1).

    A position weighs one plus the sizes of its light subtrees. Lay the
    weights of a path of total S end to end on (0,S]. The level of a position
    is one plus the largest exponent of a power of two dividing a point of
    its interval. Two points of equal exponent have one of a larger exponent
    between them. So a parent has a strictly higher level than its children,
    and equal levels are never ancestors of each other.

    The root's level is at most bit_width(S). A position of weight w has at
    least the level bit_width(w). The vertex above a path has weight above S,
    so climbing search trees to the root of the forest takes at most
    log2(n) parent steps plus log2(n) moves between paths.
    """
    var n = len(forest)
    var links = List[_PathLink](length=n, fill=_PathLink(-1, -1, -1, 0))
    var spine = List[Int]()
    for i in range(n):
        var v = forest._vertices[i]
        var head = forest._head[v]
        if v == head:
            spine.clear()
        var before = forest._size[head] - forest._size[v]
        var after = forest._size[head]
        if i + 1 < n and forest._head[forest._vertices[i + 1]] == head:
            after -= forest._size[forest._vertices[i + 1]]
        # The top differing bit of the bounds is set in after, so clearing
        # the lower bits of after gives the most divisible point.
        links[i].level = Int(bit_width(before ^ after))
        var left = -1
        while (
            len(spine) and links[spine[len(spine) - 1]].level < links[i].level
        ):
            left = spine.pop()
        if left != -1:
            links[i].left = left
            links[left].parent = i
        if len(spine):
            links[spine[len(spine) - 1]].right = i
            links[i].parent = spine[len(spine) - 1]
        spine.append(i)
    return links^


struct HeavyLightTree[M: Monoid](Copyable, Movable, Sized):
    """Vertex values with point assignment and ordered path/subtree aggregates.

    O(n+1) build/copy/storage; O(log(n+1)) worst-case set, path query and
    subtree query under constant-cost monoid operations. Search trees on the
    heavy paths hold aggregates in both directions, for noncommutative
    policies. A segment tree over the preorder answers subtree queries.
    """

    var _hld: HeavyLightDecomposition
    var _forward: SegmentTree[Self.M]
    var _links: List[_PathLink]
    # Aggregates of each search subtree by increasing and decreasing position.
    var _down: List[Self.M.Value]
    var _up: List[Self.M.Value]

    def __init__(
        out self, parents: List[Int], values: List[Self.M.Value]
    ) raises:
        """Borrow List inputs with the same contract as the span overload."""
        self = Self(Span(parents), Span(values))

    def __init__(
        out self, parents: ImmSpan[Int, _], values: ImmSpan[Self.M.Value, _]
    ) raises:
        """Validate forest and copy one value per vertex; lengths must match.

        Empty inputs are valid. Values are indexed by vertex ID, not preorder.
        """
        if len(parents) != len(values):
            raise Error("one value per forest vertex is required")
        self._hld = HeavyLightDecomposition(parents)
        var ordered = List[Self.M.Value](capacity=len(values))
        for v in self._hld._forest._vertices:
            ordered.append(values[v].copy())
        self._forward = SegmentTree[Self.M](ordered)
        self._links = _path_trees(self._hld._forest)
        self._up = ordered.copy()
        self._down = ordered^
        # Parents come before children, so aggregate in reverse.
        var order = List[Int](capacity=len(values))
        for i in range(len(values)):
            if self._links[i].parent == -1:
                order.append(i)
        for k in range(len(values)):
            ref link = self._links[order[k]]
            if link.left != -1:
                order.append(link.left)
            if link.right != -1:
                order.append(link.right)
        for i in reversed(order):
            self._pull(i)

    def __len__(self) -> Int:
        """Read number of vertices in O(1), zero for empty input."""
        return len(self._forward)

    def _value(self, i: Int) -> ref[self._forward._nodes[0]] Self.M.Value:
        return self._forward._nodes[self._forward._base + i]

    def _pull(mut self, i: Int):
        var left = self._links[i].left
        var right = self._links[i].right
        var down = self._value(i).copy()
        var up = down.copy()
        if left != -1:
            down = Self.M.combine(self._down[left], down)
            up = Self.M.combine(up, self._up[left])
        if right != -1:
            down = Self.M.combine(down, self._down[right])
            up = Self.M.combine(self._up[right], up)
        self._down[i] = down^
        self._up[i] = up^

    def get(self, vertex: Int) raises -> Self.M.Value:
        """Independent vertex value copy in O(1); invalid vertex raises."""
        return self._forward.get(self._hld.position(vertex))

    def set(mut self, vertex: Int, value: Self.M.Value) raises:
        """Copy-assign vertex in O(log(n+1)); invalid IDs raise before mutation.

        Topology and previously returned copies stay valid; input is borrowed.
        """
        var i = self._hld.position(vertex)
        self._forward.set(i, value)
        while i != -1:
            self._pull(i)
            i = self._links[i].parent

    def _append[up: Bool](self, mut total: Self.M.Value, i: Int):
        # Append i and the search subtree on its far side.
        total = Self.M.combine(total, self._value(i))
        var next = self._links[i].left if up else self._links[i].right
        if next != -1:
            ref side = self._up if up else self._down
            total = Self.M.combine(total, side[next])

    def _prepend[up: Bool](self, mut total: Self.M.Value, i: Int):
        # Prepend i and the search subtree on its near side.
        total = Self.M.combine(self._value(i), total)
        var next = self._links[i].right if up else self._links[i].left
        if next != -1:
            ref side = self._up if up else self._down
            total = Self.M.combine(side[next], total)

    def _between[
        up: Bool
    ](
        self,
        first: Int,
        last: Int,
        var prefix: Self.M.Value,
        var suffix: Self.M.Value,
    ) -> Self.M.Value:
        # Both positions lie on one heavy path. Climb to the lowest common
        # ancestor in its search tree. Only that node is above both.
        var i = first
        var j = last
        while i != j:
            if self._links[i].level < self._links[j].level:
                if i <= first if up else i >= first:
                    self._append[up](prefix, i)
                i = self._links[i].parent
            else:
                if j >= last if up else j <= last:
                    self._prepend[up](suffix, j)
                j = self._links[j].parent
        return Self.M.combine(Self.M.combine(prefix, self._value(i)), suffix)

    def query_path(self, first: Int, second: Int) raises -> Self.M.Value:
        """Ordered inclusive path aggregate in O(log(n+1)), without mutation.

        Invalid/disconnected endpoints raise. Self-path returns its value.
        Uses O(1) temporary aggregates; returns an owning value.
        """
        self._hld._require_path(first, second)
        ref forest = self._hld._forest
        var prefix = Self.M.identity()
        var suffix = Self.M.identity()
        var u = first
        var v = second
        while forest._head[u] != forest._head[v]:
            var hu = forest._head[u]
            var hv = forest._head[v]
            if forest._depth[hu] >= forest._depth[hv]:
                var start = forest._position[u]
                var i = start
                while i != -1:
                    if i <= start:
                        self._append[up=True](prefix, i)
                    i = self._links[i].parent
                u = forest._parents[hu]
            else:
                var start = forest._position[v]
                var i = start
                while i != -1:
                    if i <= start:
                        self._prepend[up=False](suffix, i)
                    i = self._links[i].parent
                v = forest._parents[hv]
        var i = forest._position[u]
        var j = forest._position[v]
        if i > j:
            return self._between[up=True](i, j, prefix^, suffix^)
        return self._between[up=False](i, j, prefix^, suffix^)

    def query_subtree(self, vertex: Int) raises -> Self.M.Value:
        """Owning aggregate in heavy-first preorder, including vertex.

        O(log(n+1)), no mutation; invalid vertex raises. Child size ties use
        ascending vertex ID; heavy child precedes remaining ascending children.
        """
        var start, end = self._hld.subtree_range(vertex)
        return self._forward.query(start, end)
