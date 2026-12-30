"""Linear extraction of a Kuratowski subdivision. See docs/blue1/planarity.md."""

from .undirected_components import UndirectedEdge, _incidence
from ._left_right import _Orientation, _Rotation, _Sides, _rows, _simple_planar


struct _SearchTree(Movable):
    """The DFS forest renumbered in preorder. Subtrees are ranges."""

    var index: List[Int]
    var parent: List[Int]
    var stop: List[Int]
    var entry: List[Int]
    var depth: List[Int]
    var returns: List[List[Int]]

    def __init__(out self, g: _Orientation):
        var n = len(g.depth)
        var children = _rows(n)
        for u in range(n):
            if g.entering[u] >= 0:
                children[g.tail[g.entering[u]]].append(u)
        # Finish locals first. Mojo 1.3.0 can free a local early in a loop
        # while a field is still unset.
        var index = List[Int](length=n, fill=-1)
        var parent = List[Int](capacity=n)
        var entry = List[Int](capacity=n)
        var depth = List[Int](capacity=n)
        var stack = List[Int](capacity=n)
        for u in range(n - 1, -1, -1):
            if g.entering[u] < 0:
                stack.append(u)
        while stack:
            var u = stack.pop()
            var e = g.entering[u]
            index[u] = len(parent)
            parent.append(index[g.tail[e]] if e >= 0 else -1)
            entry.append(e)
            depth.append(g.depth[u])
            for child in children[u]:
                stack.append(child)
        var stop = List[Int](capacity=n)
        for v in range(n):
            stop.append(v + 1)
        for v in range(n - 1, 0, -1):
            var p = parent[v]
            if p >= 0:
                stop[p] = max(stop[p], stop[v])
        # Return edges by their upper endpoint.
        var returns = _rows(n)
        for e in range(len(g.tail)):
            if g.entering[g.tip[e]] != e:
                returns[index[g.tip[e]]].append(e)
        self.index = index^
        self.parent = parent^
        self.stop = stop^
        self.entry = entry^
        self.depth = depth^
        self.returns = returns^


struct _OuterFaces(Movable):
    """Outer cycles of the biconnected parts in Boyer-Myrvold edge addition.

    Node v < n is a vertex. Node n+c is the copy of c's parent that tops
    the part entered through tree edge (parent, c). Two unordered links
    per node form each cycle. Vertices without further use are unlinked,
    so no interior rotation is stored.
    """

    var _n: Int
    var _link: List[Int]
    var _seen: List[Int]
    var _flag: List[Int]
    var _reach: List[Int]
    var _low: List[Int]
    var _merged: List[Bool]
    # Children by ascending low height. Skip merged ones lazily.
    var _child: List[Int]
    var _next_child: List[Int]
    # Pertinent parts below a vertex, without and with higher returns.
    var _inner: List[Int]
    var _outer: List[Int]
    var _next_root: List[Int]

    def __init__(out self, tree: _SearchTree, g: _Orientation):
        var n = len(tree.parent)
        self._n = n
        self._link = List[Int](length=4 * n, fill=-1)
        self._seen = List[Int](length=2 * n, fill=-1)
        self._flag = List[Int](length=n, fill=-1)
        self._reach = tree.depth.copy()
        self._low = tree.depth.copy()
        self._merged = List[Bool](length=n, fill=False)
        self._child = List[Int](length=n, fill=-1)
        self._next_child = List[Int](length=n, fill=-1)
        self._inner = List[Int](length=n, fill=-1)
        self._outer = List[Int](length=n, fill=-1)
        self._next_root = List[Int](length=n, fill=-1)
        for v in range(n):
            for e in tree.returns[v]:
                var w = tree.index[g.tail[e]]
                self._reach[w] = min(self._reach[w], tree.depth[v])
            for side in range(2):
                self._link[2 * v + side] = n + v
                self._link[2 * (n + v) + side] = v
        var buckets = _rows(n)
        for v in range(n - 1, -1, -1):
            self._low[v] = min(self._low[v], self._reach[v])
            var p = tree.parent[v]
            if p >= 0:
                self._low[p] = min(self._low[p], self._low[v])
                buckets[self._low[v]].append(v)
        for height in range(n - 1, -1, -1):
            for c in buckets[height]:
                var p = tree.parent[c]
                self._next_child[c] = self._child[p]
                self._child[p] = c

    def _step(self, x: Int, side: Int) -> Tuple[Int, Int]:
        # Leave x by side. Return the neighbor and the side it is entered by.
        # In a cycle of two nodes both links agree, so keep the side.
        var y = self._link[2 * x + side]
        if self._link[2 * y + side] == x:
            return (y, side)
        return (y, 1 - side)

    def _external(mut self, w: Int, height: Int) -> Bool:
        # Whether w or an unmerged part below it returns above this height.
        if self._reach[w] < height:
            return True
        while self._child[w] >= 0 and self._merged[self._child[w]]:
            self._child[w] = self._next_child[self._child[w]]
        var c = self._child[w]
        return c >= 0 and self._low[c] < height

    def _pertinent(self, w: Int, v: Int) -> Bool:
        return self._flag[w] == v or self._inner[w] >= 0 or self._outer[w] >= 0

    def _walk_up(mut self, tree: _SearchTree, w: Int, v: Int):
        # Search both ways around each cycle, so that the cost is within
        # twice the shorter way. Record the parts between w and v.
        var x = w
        var y = w
        var x_side = 1
        var y_side = 0
        while self._seen[x] != v and self._seen[y] != v:
            self._seen[x] = v
            self._seen[y] = v
            var root = x if x >= self._n else y
            if root >= self._n:
                var c = root - self._n
                var z = tree.parent[c]
                if z == v:
                    return
                if self._low[c] < tree.depth[v]:
                    self._next_root[c] = self._outer[z]
                    self._outer[z] = c
                else:
                    self._next_root[c] = self._inner[z]
                    self._inner[z] = c
                x = z
                y = z
                x_side = 1
                y_side = 0
            else:
                x, x_side = self._step(x, 1 - x_side)
                y, y_side = self._step(y, 1 - y_side)

    def _unlink_inactive(mut self, root: Int, side: Int, v: Int, height: Int):
        # Drop vertices next to a pertinent root that are no longer needed.
        var w, entered = self._step(root, side)
        while not self._pertinent(w, v) and not self._external(w, height):
            w, entered = self._step(w, 1 - entered)
        self._link[2 * root + side] = w
        self._link[2 * w + entered] = root

    def _merge(mut self, z: Int, entered: Int, root: Int, side: Int):
        # Identify the copy with z. The way through side becomes interior.
        var t, t_side = self._step(root, 1 - side)
        self._link[2 * t + t_side] = z
        self._link[2 * z + entered] = t
        var c = root - self._n
        self._merged[c] = True
        if self._inner[z] == c:
            self._inner[z] = self._next_root[c]
        else:
            self._outer[z] = self._next_root[c]

    def _walk_down(mut self, c: Int, v: Int, height: Int):
        # Add the return edges from below c to v that still fit.
        var top = self._n + c
        var stack = List[Tuple[Int, Int, Int, Int]]()
        for side in range(2):
            var w, entered = self._step(top, side)
            while w != top:
                if self._flag[w] == v:
                    while stack:
                        var z, z_side, root, root_side = stack.pop()
                        self._merge(z, z_side, root, root_side)
                    self._link[2 * top + side] = w
                    self._link[2 * w + entered] = top
                    self._flag[w] = -1
                var below = self._inner[w]
                if below < 0:
                    below = self._outer[w]
                if below >= 0:
                    # Prefer a way that does not cover an external vertex.
                    var root = self._n + below
                    self._unlink_inactive(root, 0, v, height)
                    self._unlink_inactive(root, 1, v, height)
                    var x, x_side = self._step(root, 0)
                    var y, y_side = self._step(root, 1)
                    var px = self._pertinent(x, v)
                    var py = self._pertinent(y, v)
                    var way = 1
                    if px and (
                        not py
                        or not self._external(x, height)
                        or self._external(y, height)
                    ):
                        way = 0
                    stack.append((w, entered, root, way))
                    w = y if way else x
                    entered = y_side if way else x_side
                elif self._external(w, height):
                    break
                else:
                    w, entered = self._step(w, 1 - entered)
            if stack:
                return
            if w != top:
                self._link[2 * top + side] = w
                self._link[2 * w + entered] = top


def _critical_child(tree: _SearchTree, g: _Orientation) -> Optional[Int]:
    # Add return edges by descending upper endpoint v. Return the child of
    # v whose subtree first fails to embed, or None for a planar graph.
    var faces = _OuterFaces(tree, g)
    var n = len(tree.parent)
    for v in range(n - 1, -1, -1):
        for e in tree.returns[v]:
            var w = tree.index[g.tail[e]]
            faces._flag[w] = v
            faces._walk_up(tree, w, v)
        var c = v + 1
        while c < tree.stop[v]:
            faces._walk_down(c, v, tree.depth[v])
            c = tree.stop[c]
        for e in tree.returns[v]:
            var w = tree.index[g.tail[e]]
            if faces._flag[w] == v:
                while tree.parent[w] != v:
                    w = tree.parent[w]
                return w
    return None


struct _Branch(Movable):
    """A critical subtree H below v with v and the higher ancestors apart.

    Vertices are offsets from the child. Label 0 marks an edge to v and
    label 1 an edge to a higher ancestor. Collect certificate edges.
    """

    var _base: Int
    var _size: Int
    var _parent: List[Int]
    var _stop: List[Int]
    # The head of a biconnected part is its vertex below the part's top.
    # Each vertex names the head of the part holding its parent edge.
    var _head: List[Int]
    var _exit: List[List[Int]]
    var _hang: List[List[Int]]
    var _below: List[List[Int]]
    var _keep: List[Bool]
    var _highest: Int

    def __init__(
        out self,
        tree: _SearchTree,
        base: Int,
        edges: List[UndirectedEdge],
        mut inner: List[Int],
    ):
        # Also append the edge positions inside H to inner.
        var k = tree.stop[base] - base
        var parent = List[Int](capacity=k)
        var stop = List[Int](capacity=k)
        var low = List[Int](capacity=k)
        for i in range(k):
            parent.append(max(tree.parent[base + i] - base, -1))
            stop.append(tree.stop[base + i] - base)
            low.append(i)
        var exit: List[List[Int]] = [
            List[Int](length=k, fill=-1),
            List[Int](length=k, fill=-1),
        ]
        for e in range(len(edges)):
            var a = tree.index[edges[e].u]
            var b = tree.index[edges[e].v]
            if a > b:
                swap(a, b)
            if b < base or b >= base + k:
                continue
            if a >= base:
                inner.append(e)
                low[b - base] = min(low[b - base], a - base)
            else:
                exit[Int(a != tree.parent[base])][b - base] = e

        var head = List[Int](length=k, fill=0)
        for i in range(k - 1, 0, -1):
            # Ignore the parent edge itself, which cannot go above it.
            var p = parent[i]
            low[p] = min(low[p], low[i])
        for i in range(1, k):
            var p = parent[i]
            head[i] = i if low[i] >= p else head[p]

        # Count labels in whole subtrees, and in what hangs off each
        # vertex outside the part that holds its parent edge.
        var subtree = _rows(2)
        var hang = _rows(2)
        for label in range(2):
            var own = List[Int](capacity=k)
            for e in exit[label]:
                own.append(Int(e >= 0))
            var below = own.copy()
            for i in range(k - 1, 0, -1):
                var p = parent[i]
                below[p] += below[i]
                if head[i] == i:
                    own[p] += below[i]
            subtree[label] = below^
            hang[label] = own^
        self._base = base
        self._size = k
        self._parent = parent^
        self._stop = stop^
        self._head = head^
        self._exit = exit^
        self._hang = hang^
        self._below = subtree^
        self._keep = List[Bool](length=len(edges), fill=False)
        self._highest = tree.parent[base]

    def _outside(self, h: Int, label: Int) -> Bool:
        return self._below[label][0] > self._below[label][h]

    def _climb(mut self, tree: _SearchTree, var a: Int, var b: Int):
        # Keep the tree path between two vertices of the whole tree.
        while a != b:
            if a < b:
                swap(a, b)
            self._keep[tree.entry[a]] = True
            a = tree.parent[a]

    def _across(
        self, tree: _SearchTree, edges: List[UndirectedEdge], e: Int, w: Int
    ) -> Int:
        # The other end of an edge inside H.
        ref edge = edges[e]
        var both = tree.index[edge.u] + tree.index[edge.v]
        return both - 2 * self._base - w

    def _leave(
        mut self, tree: _SearchTree, edges: List[UndirectedEdge], e: Int
    ):
        # Keep an edge from H to v or to a higher ancestor.
        self._keep[e] = True
        self._highest = min(
            self._highest,
            min(tree.index[edges[e].u], tree.index[edges[e].v]),
        )

    def _spoke(
        mut self,
        tree: _SearchTree,
        edges: List[UndirectedEdge],
        x: Int,
        label: Int,
        start: Int,
        stop: Int,
    ) -> Bool:
        # Keep a path from x over some vertex in the range out by label.
        for w in range(start, stop):
            var e = self._exit[label][w]
            if e < 0:
                continue
            self._leave(tree, edges, e)
            self._climb(tree, self._base + w, self._base + x)
            return True
        return False

    def _spoke_outside(
        mut self,
        tree: _SearchTree,
        edges: List[UndirectedEdge],
        h: Int,
        label: Int,
    ):
        # From the top of part h, avoiding the subtree of h.
        var x = self._parent[h]
        if not self._spoke(tree, edges, x, label, 0, h):
            _ = self._spoke(tree, edges, x, label, self._stop[h], self._size)

    def _spoke_hanging(
        mut self,
        tree: _SearchTree,
        edges: List[UndirectedEdge],
        x: Int,
        label: Int,
    ):
        # From x, avoiding the part that holds its parent edge.
        if self._spoke(tree, edges, x, label, x, x + 1):
            return
        var h = x + 1
        while h < self._stop[x]:
            if self._head[h] == h and self._spoke(
                tree, edges, x, label, h, self._stop[h]
            ):
                return
            h = self._stop[h]

    def split_vertex(
        mut self,
        tree: _SearchTree,
        edges: List[UndirectedEdge],
        inner: List[Int],
    ) -> Bool:
        # Three branches at one vertex, each reaching both v and higher.
        var heads = _rows(self._size)
        for h in range(1, self._size):
            if self._head[h] == h and self._below[0][h] and self._below[1][h]:
                heads[self._parent[h]].append(h)
        for x in range(self._size):
            # The rest of H above x is one more branch.
            var above = (
                x > 0
                and self._below[0][0] > self._hang[0][x]
                and self._below[1][0] > self._hang[1][x]
            )
            if len(heads[x]) + Int(above) < 3:
                continue
            for i in range(3 - Int(above)):
                var h = heads[x][i]
                for label in range(2):
                    _ = self._spoke(tree, edges, x, label, h, self._stop[h])
            if above:
                self._spokes_above(tree, edges, inner, x)
            return True
        return False

    def _spokes_above(
        mut self,
        tree: _SearchTree,
        edges: List[UndirectedEdge],
        inner: List[Int],
        x: Int,
    ):
        # Search H without x from its parent. Both paths join before x, as
        # tree paths through different children of x would not.
        var adj = _rows(self._size)
        for e in inner:
            var a = tree.index[edges[e].u] - self._base
            var b = tree.index[edges[e].v] - self._base
            adj[a].append(e)
            adj[b].append(e)
        var entry = List[Int](length=self._size, fill=-1)
        var start = self._parent[x]
        entry[x] = tree.entry[self._base + x]
        entry[start] = entry[x]
        var queue: List[Int] = [start]
        var i = 0
        while i < len(queue):
            var u = queue[i]
            i += 1
            for e in adj[u]:
                var w = self._across(tree, edges, e, u)
                if entry[w] < 0:
                    entry[w] = e
                    queue.append(w)
        for label in range(2):
            for w in queue:
                if self._exit[label][w] < 0:
                    continue
                self._leave(tree, edges, self._exit[label][w])
                var u = w
                while u != x:
                    self._keep[entry[u]] = True
                    u = self._across(tree, edges, entry[u], u)
                break

    def crossed_cycle(
        mut self,
        tree: _SearchTree,
        edges: List[UndirectedEdge],
        walk: List[Tuple[Int, Int]],
    ) -> Bool:
        # The walk gives (tail, edge) around the face of H that held the
        # ancestors. Its steps in one part form that part's outer cycle.
        var cycles = _rows(self._size)
        for i in range(len(walk)):
            var tip = walk[i + 1 if i + 1 < len(walk) else 0][0]
            cycles[self._head[max(walk[i][0], tip)]].append(i)
        for h in range(1, self._size):
            if len(cycles[h]) < 3:
                continue
            var labels = List[Int](capacity=len(cycles[h]))
            var both = List[Int]()
            for i in cycles[h]:
                var x = walk[i][0]
                var mask = 0
                for label in range(2):
                    var found = (
                        self._outside(h, label) if x
                        == self._parent[h] else self._hang[label][x]
                        > 0
                    )
                    mask |= Int(found) << label
                if mask == 3:
                    both.append(len(labels))
                labels.append(mask)
            var spokes = _alternating(labels)
            if len(spokes) < 4 and len(both) >= 3:
                spokes = [(both[i // 2], i % 2) for i in range(6)]
            if len(spokes) < 4:
                continue
            for i in cycles[h]:
                self._keep[walk[i][1]] = True
            for spoke in spokes:
                var x = walk[cycles[h][spoke[0]]][0]
                if x == self._parent[h]:
                    self._spoke_outside(tree, edges, h, spoke[1])
                else:
                    self._spoke_hanging(tree, edges, x, spoke[1])
            return True
        return False


def _alternating(labels: List[Int]) -> List[Tuple[Int, Int]]:
    # Four distinct cyclic positions with labels 0,1,0,1 or 1,0,1,0.
    # Any solution can be moved to include the first labelled position.
    var start = 0
    while start < len(labels) and labels[start] == 0:
        start += 1
    for first in range(2):
        var chosen = List[Tuple[Int, Int]]()
        for i in range(start, len(labels)):
            var wanted = (first + len(chosen)) % 2
            if labels[i] & (1 << wanted):
                chosen.append((i, wanted))
                if len(chosen) == 4:
                    return chosen^
            elif i == start:
                break
    return []


def _outer_walk(
    k: Int, edges: List[UndirectedEdge], positions: List[Int], inside: Int
) raises -> List[Tuple[Int, Int]]:
    # Embed the first inside edges plus an apex k joined by the others.
    # Walk around the face left by deleting the apex.
    var g = _Orientation(k + 1, edges)
    var sides = _Sides(len(edges))
    if not sides.consistent(g):
        raise Error("critical subtree is not planar")
    sides.resolve()
    var embedding = _Rotation(k + 1, len(edges))
    var rows = embedding.embed(g, sides.side)
    var successor = List[Int](length=2 * inside, fill=-1)
    var start = -1
    for u in range(k):
        var row = List[Int](capacity=len(rows[u]))
        var after = -1
        for e in rows[u]:
            if e >= inside:
                after = len(row)
            else:
                row.append(2 * e + Int(edges[e].v == u))
        for i in range(len(row)):
            successor[row[i] ^ 1] = row[i + 1 if i + 1 < len(row) else 0]
        if after >= 0 and row:
            start = row[after if after < len(row) else 0]
    if start < 0:
        raise Error("critical subtree has no returns")
    var walk = List[Tuple[Int, Int]]()
    var d = start
    while True:
        ref edge = edges[d // 2]
        walk.append((edge.v if d % 2 else edge.u, positions[d // 2]))
        d = successor[d]
        if d == start:
            return walk^


def _bounded_obstruction(
    edges: List[UndirectedEdge], g: _Orientation
) raises -> List[Bool]:
    # Mark a nonplanar subgraph made from a bounded number of paths.
    var tree = _SearchTree(g)
    guard case .some(base) = _critical_child(tree, g) else:
        raise Error("missing critical subtree")
    var positions = List[Int]()
    var branch = _Branch(tree, base, edges, positions)
    if not branch.split_vertex(tree, edges, positions):
        var k = branch._size
        var local = List[UndirectedEdge](capacity=len(positions) + k)
        for e in positions:
            local.append(
                UndirectedEdge(
                    tree.index[edges[e].u] - base, tree.index[edges[e].v] - base
                )
            )
        for x in range(k):
            if branch._exit[0][x] >= 0 or branch._exit[1][x] >= 0:
                local.append(UndirectedEdge(x, k))
        var walk = _outer_walk(k, local, positions, len(positions))
        if not branch.crossed_cycle(tree, edges, walk):
            raise Error("critical subtree has no obstruction")
    # Join v to the higher ancestors in use.
    branch._climb(tree, tree.parent[base], branch._highest)
    return branch._keep.copy()


def _kernel(
    n: Int, edges: List[UndirectedEdge], var live: List[Bool]
) raises -> Tuple[Int, List[UndirectedEdge], List[List[Int]]]:
    # Strip leaf edges, then represent each maximal degree-two path
    # by one edge. Duplicate paths and pure cycles are harmless.
    var adj = _incidence(n, edges)
    var degree = List[Int](length=n, fill=0)
    for i in range(len(edges)):
        if live[i]:
            degree[edges[i].u] += 1
            degree[edges[i].v] += 1
    var todo = [u for u in range(n) if degree[u] == 1]
    while todo:
        var u = todo.pop()
        for i in adj[u]:
            if live[i]:
                live[i] = False
                var v = edges[i]._other(u)
                degree[u] -= 1
                degree[v] -= 1
                if degree[v] == 1:
                    todo.append(v)
    var branch = List[Int](length=n, fill=-1)
    var size = 0
    for u in range(n):
        if degree[u] > 2:
            branch[u] = size
            size += 1
    var mark = List[Int](length=n, fill=-1)
    var arcs = List[UndirectedEdge]()
    var paths = List[List[Int]]()
    for u in range(n):
        if branch[u] < 0:
            continue
        for first in adj[u]:
            if not live[first]:
                continue
            var path = List[Int]()
            var v = u
            var e = first
            while True:
                live[e] = False
                path.append(e)
                v = edges[e]._other(v)
                if branch[v] >= 0:
                    break
                e = -1
                for candidate in adj[v]:
                    if live[candidate]:
                        e = candidate
                        break
                if e < 0:
                    raise Error("incomplete subdivision path")
            if v != u and mark[v] != u:
                mark[v] = u
                arcs.append(UndirectedEdge(branch[u], branch[v]))
                paths.append(path^)
    return (size, arcs^, paths^)


def _kuratowski(
    n: Int, edges: List[UndirectedEdge], g: _Orientation
) raises -> List[Int]:
    """Select a subdivision of K5 or K3,3 in a nonplanar simple graph.

    Borrow the graph and its orientation. O(1+V+E) worst-case time and
    space. Raise if the graph is planar.
    """
    var size, arcs, paths = _kernel(n, edges, _bounded_obstruction(edges, g))
    # At most 15 paths remain. Drop each one that is not needed.
    var i = len(arcs)
    while i:
        i -= 1
        var trial = arcs.copy()
        _ = trial.pop(i)
        if not _simple_planar(size, trial):
            arcs = trial^
            _ = paths.pop(i)
    var witness = List[Int]()
    for path in paths:
        witness.extend(path.copy())
    return witness^
