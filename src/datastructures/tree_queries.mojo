"""Validated static forests, binary lifting and ordered heavy-light queries.

See docs/tree-queries.md for contracts, invariants and complexity proofs.
"""
from .segment_tree import SegmentTree
from .monoid import Monoid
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
    """Static LCA index: O(n log(n+1)+1) build/copy/storage; no recursion."""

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

    def path_ranges(self, first: Int, second: Int) raises -> List[PathRange]:
        """Owned ordered ranges from first to second, including both endpoints.

        O(log(n+1)) time/output space. Invalid IDs or disconnected pairs raise.
        Self-paths contain one vertex. No mutation; returned snapshots persist.
        """
        self._forest._check(first)
        self._forest._check(second)
        if self._forest._root[first] != self._forest._root[second]:
            raise Error("path endpoints are disconnected")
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


struct HeavyLightTree[M: Monoid](Copyable, Movable, Sized):
    """Vertex values with point assignment and ordered path/subtree aggregates.

    O(n+1) build/copy/storage; O(log(n+1)) set/subtree query, O(log²(n+1))
    path query under constant-cost monoid operations. Owns two segment trees
    to support noncommutative policies in either path direction.
    """

    var _hld: HeavyLightDecomposition
    var _forward: SegmentTree[Self.M]
    var _backward: SegmentTree[Self.M]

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
        var reversed_values = List[Self.M.Value](capacity=len(values))
        for v in self._hld._forest._vertices:
            ordered.append(values[v].copy())
        for i in range(len(values) - 1, -1, -1):
            reversed_values.append(ordered[i].copy())
        self._forward = SegmentTree[Self.M](ordered)
        self._backward = SegmentTree[Self.M](reversed_values)

    def __len__(self) -> Int:
        """Read number of vertices in O(1), zero for empty input."""
        return len(self._forward)

    def get(self, vertex: Int) raises -> Self.M.Value:
        """Independent vertex value copy in O(1); invalid vertex raises."""
        return self._forward.get(self._hld.position(vertex))

    def set(mut self, vertex: Int, value: Self.M.Value) raises:
        """Copy-assign vertex in O(log(n+1)); invalid IDs raise before mutation.

        Topology and previously returned copies stay valid; input is borrowed.
        """
        var position = self._hld.position(vertex)
        self._forward.set(position, value)
        self._backward.set(len(self) - 1 - position, value)

    def query_path(self, first: Int, second: Int) raises -> Self.M.Value:
        """Ordered inclusive path aggregate in O(log²(n+1)), without mutation.

        Invalid/disconnected endpoints raise. Self-path returns its value.
        Uses O(log(n+1)) temporary ranges; returns an owning value.
        """
        var result = Self.M.identity()
        var ranges = self._hld.path_ranges(first, second)
        for part in ranges:
            if part.reverse:
                result = Self.M.combine(
                    result,
                    self._backward.query(
                        len(self) - part.end, len(self) - part.start
                    ),
                )
            else:
                result = Self.M.combine(
                    result, self._forward.query(part.start, part.end)
                )
        return result^

    def query_subtree(self, vertex: Int) raises -> Self.M.Value:
        """Owning aggregate in heavy-first preorder, including vertex.

        O(log(n+1)), no mutation; invalid vertex raises. Child size ties use
        ascending vertex ID; heavy child precedes remaining ascending children.
        """
        var start, end = self._hld.subtree_range(vertex)
        return self._forward.query(start, end)
