"""Iterative low links. See docs/blue1/graph_blocks.md."""
from .undirected_components import UndirectedEdge, _incidence


@fieldwise_init
struct GraphBlocks(Copyable, Movable):
    var articulation: List[Bool]
    var bridge: List[Bool]
    var block: List[Int]


def graph_blocks(n: Int, edges: List[UndirectedEdge]) raises -> GraphBlocks:
    var adj = _incidence(n, edges)
    var cut = List[Bool](length=n, fill=False)
    var bridge = List[Bool](length=len(edges), fill=False)
    var block = List[Int](length=len(edges), fill=-1)
    var seen = List[Int](length=n, fill=0)
    var low = seen.copy()
    var cursor = seen.copy()
    var incoming = List[Int](length=n, fill=-1)
    var stack = List[Int]()
    var pending = List[Int]()
    var tick = 0
    var count = 0
    for root in range(n):
        if seen[root]:
            continue
        var children = 0
        stack.append(root)
        tick += 1
        seen[root] = tick
        low[root] = tick
        while len(stack):
            var u = stack[len(stack) - 1]
            if cursor[u] < len(adj[u]):
                var i = adj[u][cursor[u]]
                cursor[u] += 1
                if i == incoming[u]:
                    continue
                var v = edges[i]._other(u)
                if v == u:
                    if block[i] < 0:
                        block[i] = count
                        count += 1
                elif not seen[v]:
                    if u == root:
                        children += 1
                    incoming[v] = i
                    pending.append(i)
                    tick += 1
                    seen[v] = tick
                    low[v] = tick
                    stack.append(v)
                elif seen[v] < seen[u]:
                    pending.append(i)
                    low[u] = min(low[u], seen[v])
                continue
            _ = stack.pop()
            if u == root:
                cut[u] = children > 1
                break
            var p = stack[len(stack) - 1]
            low[p] = min(low[p], low[u])
            if low[u] >= seen[p]:
                if p != root:
                    cut[p] = True
                bridge[incoming[u]] = low[u] > seen[p]
                while True:
                    var e = pending.pop()
                    block[e] = count
                    if e == incoming[u]:
                        break
                count += 1
    return GraphBlocks(cut^, bridge^, block^)
