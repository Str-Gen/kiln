"""Hopcroft–Karp matching and König cover; see docs/bipartite-matching.md."""

from std.collections import ImmSpan, Span
from std.sys import size_of


@fieldwise_init
struct BipartiteEdge(Copyable, Movable):
    """Partition-local (left, right) IDs; unchecked O(1) construction/copy/move.
    """

    var left: Int
    var right: Int


@fieldwise_init
struct BipartiteMatchingResult(Copyable, Movable):
    """Owned certificate, O(V+1) storage/copy and O(1) move.

    pairs is ordered by left ID; left_mate/right_mate use -1 for unmatched.
    cover_left/cover_right are ascending partition-local minimum-cover IDs.
    cardinality equals len(pairs) and total cover size. No references escape;
    caller edits can invalidate this certificate. Input edits cannot affect it.
    """

    var cardinality: Int
    var pairs: List[BipartiteEdge]
    var left_mate: List[Int]
    var right_mate: List[Int]
    var cover_left: List[Int]
    var cover_right: List[Int]


def hopcroft_karp(
    left_count: Int, right_count: Int, edges: List[BipartiteEdge]
) raises -> BipartiteMatchingResult:
    """Borrow a List with the same contract as the span overload."""
    return hopcroft_karp(left_count, right_count, Span(edges))


def hopcroft_karp(
    left_count: Int, right_count: Int, edges: ImmSpan[BipartiteEdge, _]
) raises -> BipartiteMatchingResult:
    """Borrow an edge list and solve from empty without mutating input.

    Require nonnegative partition sizes and 0 <= endpoints < their partition
    size; invalid sizes/endpoints or unrepresentable storage raise before
    allocation. Either partition may be empty. Duplicate edges are accepted,
    counted in E, and cannot increase cardinality. Empty graphs return empty
    pairs/cover and unmatched mate arrays. Ties follow input adjacency order,
    deterministically, without promising a particular optimum across solvers.
    Worst-case O((V+E)*sqrt(V)+1) time, O(V+E+1) total storage, including output.
    Allocation failure follows stdlib behavior. No generic payload is stored;
    application labels can be mapped to dense partition-local IDs.
    """
    comptime LIMIT = Int.max // (4 * size_of[Int]())
    if left_count < 0 or right_count < 0:
        raise Error("negative bipartite partition size")
    if left_count > LIMIT or right_count > LIMIT - left_count:
        raise Error("bipartite vertex storage is too large")
    if len(edges) > LIMIT:
        raise Error("bipartite edge storage is too large")
    for edge in edges:
        if edge.left < 0 or edge.left >= left_count:
            raise Error("bipartite left endpoint out of range")
        if edge.right < 0 or edge.right >= right_count:
            raise Error("bipartite right endpoint out of range")

    var offsets = List[Int](length=left_count + 1, fill=0)
    for edge in edges:
        offsets[edge.left + 1] += 1
    for u in range(left_count):
        offsets[u + 1] += offsets[u]
    var cursor = offsets.copy()
    var neighbors = List[Int](length=len(edges), fill=0)
    for edge in edges:
        neighbors[cursor[edge.left]] = edge.right
        cursor[edge.left] += 1
    var left_mate = List[Int](length=left_count, fill=-1)
    var right_mate = List[Int](length=right_count, fill=-1)
    var distance = List[Int](length=left_count, fill=-1)
    var queue = List[Int](length=left_count, fill=0)
    var path = List[Int](capacity=left_count)
    var cardinality = 0
    while True:
        var tail = 0
        for u in range(left_count):
            distance[u] = -1
            cursor[u] = offsets[u]
            if left_mate[u] == -1:
                distance[u] = 0
                queue[tail] = u
                tail += 1
        var head = 0
        var shortest = left_count + 1
        while head < tail:
            var u = queue[head]
            head += 1
            if distance[u] >= shortest:
                continue
            for p in range(offsets[u], offsets[u + 1]):
                var next_left = right_mate[neighbors[p]]
                if next_left == -1:
                    shortest = distance[u] + 1
                elif distance[next_left] == -1:
                    distance[next_left] = distance[u] + 1
                    queue[tail] = next_left
                    tail += 1
        if shortest == left_count + 1:
            break
        # Persistent per-phase cursors scan each edge at most once. Retiring
        # successful paths makes this a maximal vertex-disjoint shortest set.
        for root in range(left_count):
            if left_mate[root] != -1 or distance[root] != 0:
                continue
            path.append(root)
            while len(path) > 0:
                var u = path[len(path) - 1]
                var descended = False
                var augmented = False
                while cursor[u] < offsets[u + 1]:
                    var v = neighbors[cursor[u]]
                    cursor[u] += 1
                    var next_left = right_mate[v]
                    if next_left == -1:
                        if distance[u] + 1 != shortest:
                            continue
                        while len(path) > 0:
                            var ancestor = path.pop()
                            var old_right = left_mate[ancestor]
                            left_mate[ancestor] = v
                            right_mate[v] = ancestor
                            distance[ancestor] = -1
                            v = old_right
                        cardinality += 1
                        augmented = True
                        break
                    if (
                        distance[next_left] == distance[u] + 1
                        and distance[next_left] < shortest
                    ):
                        path.append(next_left)
                        descended = True
                        break
                if augmented:
                    break
                if not descended:
                    distance[u] = -1
                    _ = path.pop()

    # The final unsuccessful BFS exhausts alternating reachability from all
    # free left vertices. König's cover is (L minus Z_L) union Z_R.
    var reached_right = List[Bool](length=right_count, fill=False)
    var pairs = List[BipartiteEdge](capacity=cardinality)
    var cover_left = List[Int]()
    var cover_right = List[Int]()
    for u in range(left_count):
        if left_mate[u] != -1:
            pairs.append(BipartiteEdge(u, left_mate[u]))
        if distance[u] == -1:
            cover_left.append(u)
        else:
            for p in range(offsets[u], offsets[u + 1]):
                reached_right[neighbors[p]] = True
    for v in range(right_count):
        if reached_right[v]:
            cover_right.append(v)
    return BipartiteMatchingResult(
        cardinality, pairs^, left_mate^, right_mate^, cover_left^, cover_right^
    )
