"""Small independent inputs and adjacency matrices for graph layout tests."""

from datastructures import UndirectedEdge


def edges(n: Int, mask: Int) -> List[UndirectedEdge]:
    var result = List[UndirectedEdge]()
    var bit = 1
    for v in range(n - 1, -1, -1):
        for u in range(v):
            if bit & mask:
                result.append(UndirectedEdge(v, u))
            bit <<= 1
    return result^


def panel(n: Int) -> List[UndirectedEdge]:
    var result = List[UndirectedEdge]()
    for u in range(n):
        for v in range(n - 1, u, -1):
            if u == 0 or (3 * u + 5 * v) % 13 < 4:
                result.append(UndirectedEdge(u, v))
                if (u + v) % 2:
                    result.append(UndirectedEdge(v, u))
    return result^


def adjacency(n: Int, input: List[UndirectedEdge]) -> List[Bool]:
    var cells = List[Bool](length=n * n, fill=False)
    for e in input:
        cells[e.u * n + e.v] = True
        cells[e.v * n + e.u] = True
    return cells^


def permutation(n: Int, seed: Int) -> List[Int]:
    var a = List[Int]()
    var state = UInt64(1 + seed)
    for i in range(n):
        a.append(i)
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 29) % UInt64(i + 1))
        var swap = a[k]
        a[k] = i
        a[i] = swap
    return a^
