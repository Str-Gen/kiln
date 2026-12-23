"""Edmonds alternating searches. See docs/blue1/general_matching.md."""
from .undirected_components import UndirectedEdge, _incidence


def _ancestor(
    a: Int, b: Int, base: List[Int], parent: List[Int], mate: List[Int]
) -> Int:
    var marked = List[Bool](length=len(base), fill=False)
    var x = base[a]
    while True:
        marked[x] = True
        if mate[x] < 0:
            break
        x = base[parent[mate[x]]]
    x = base[b]
    while not marked[x]:
        x = base[parent[mate[x]]]
    return x


def _arm(
    start: Int,
    child: Int,
    common: Int,
    base: List[Int],
    mate: List[Int],
    mut parent: List[Int],
    mut blossom: List[Bool],
):
    var x = start
    var prev = child
    while base[x] != common:
        blossom[base[x]] = True
        blossom[base[mate[x]]] = True
        parent[x] = prev
        prev = mate[x]
        x = parent[prev]


def _augment(
    root: Int,
    edges: List[UndirectedEdge],
    adj: List[List[Int]],
    mut mate: List[Int],
):
    var n = len(mate)
    var base = List[Int]()
    for i in range(n):
        base.append(i)
    var parent = List[Int](length=n, fill=-1)
    var outer = List[Bool](length=n, fill=False)
    var queue: List[Int] = [root]
    outer[root] = True
    var head = 0
    while head < len(queue):
        var u = queue[head]
        head += 1
        for i in adj[u]:
            var v = edges[i]._other(u)
            if base[u] == base[v] or mate[u] == v:
                continue
            if outer[v]:
                # Join the two arms and reorient parents for later expansion.
                var common = _ancestor(u, v, base, parent, mate)
                var blossom = List[Bool](length=n, fill=False)
                _arm(u, v, common, base, mate, parent, blossom)
                _arm(v, u, common, base, mate, parent, blossom)
                for j in range(n):
                    if blossom[base[j]]:
                        base[j] = common
                        if not outer[j]:
                            outer[j] = True
                            queue.append(j)
            elif parent[v] < 0:
                parent[v] = u
                if mate[v] < 0:
                    var x = v
                    while x >= 0:
                        var p = parent[x]
                        var following = mate[p]
                        mate[x] = p
                        mate[p] = x
                        x = following
                    return
                outer[mate[v]] = True
                queue.append(mate[v])


def general_matching(n: Int, edges: List[UndirectedEdge]) raises -> List[Int]:
    var adj = _incidence(n, edges)
    var mate = List[Int](length=n, fill=-1)
    for root in range(n):
        if mate[root] < 0:
            _augment(root, edges, adj, mate)
    return mate^
