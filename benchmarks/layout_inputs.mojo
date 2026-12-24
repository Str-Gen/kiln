"""Reproducible graph layout workloads for F033–036."""

from datastructures import SimpleUndirectedGraph, UndirectedEdge


def property_value(i: Int) -> Int:
    return (37 * i + 19) % 1009 - 504


def requests(n: Int) -> List[Int]:
    var ids = List[Int](capacity=n + 3)
    var state = UInt64(329 + n)
    for _ in range(n + 3):
        state = state * 6364136223846793005 + 1442695040888963407
        ids.append(Int((state >> 29) % UInt64(n)))
    return ids^


def _label(n: Int, i: Int) -> Int:
    return n - 1 - i // 2 if i % 2 else i // 2


def network(n: Int, mode: Int) raises -> SimpleUndirectedGraph:
    comptime E = UndirectedEdge
    var e = List[E]()
    if mode == 0:
        for i in range(1, n):
            e.append(E(_label(n, i - 1), _label(n, i)))
    elif mode == 1:
        for i in range(n - 1, 0, -1):
            e.append(E(0, i))
    elif mode == 2:
        for base in range(0, n, 18):
            for i in range(base, min(base + 17, n)):
                for q in range(i + 1, min(base + 17, n)):
                    if q == i + 1 or (i + q) % 3:
                        e.append(E(i, q))
    else:
        for i in range(n):
            for q in range(min(n, i + 65) - 1, i, -1):
                if q == i + 1 or (3 * i + 5 * q) % 7 < 2:
                    e.append(E(i, q))
    return SimpleUndirectedGraph(n, e)


def order_for(n: Int, mode: Int) -> List[Int]:
    var ids = List[Int](capacity=n)
    var state = UInt64(329 + mode)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 29) % UInt64(i + 1))
        ids.append(i)
        var old = ids[k]
        ids[k] = i
        ids[i] = old
    return ids^
