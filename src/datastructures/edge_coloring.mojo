"""Constructive edge coloring of simple graphs by alternating paths and fans."""

from .simple_undirected_graph import SimpleUndirectedGraph
from .undirected_components import UndirectedEdge, _incidence


@fieldwise_init
struct EdgeColoring(Copyable, Movable):
    """Owned parallel edge and color lists. Deep copy costs O(E+1).

    Visit lower endpoints in increasing order and higher neighbors in
    stored row order. Labels are in [0,color_count). Caller edits can
    invalidate the coloring or the association between the two lists.
    """

    var edges: List[UndirectedEdge]
    var colors: List[Int]
    var color_count: Int


def _mark(row: List[Int], colors: List[Int], mut used: List[Bool], value: Bool):
    for edge in row:
        var c = colors[edge]
        if c >= 0:
            used[c] = value


def _missing(used: List[Bool]) -> Int:
    var i = 0
    while used[i]:
        i += 1
    return i


def _with_color(
    row: List[Int], colors: List[Int], wanted: Int, skip: Int = -1
) -> Int:
    for edge in row:
        if edge != skip and colors[edge] == wanted:
            return edge
    return -1


def _interchange(
    edges: List[UndirectedEdge],
    rows: List[List[Int]],
    mut colors: List[Int],
    var vertex: Int,
    var missing: Int,
    var wanted: Int,
):
    # The start has no edge of the first color. Its alternating
    # component is a path. Avoid following a recolored edge back.
    var last = -1
    while True:
        var i = _with_color(rows[vertex], colors, wanted, last)
        if i < 0:
            return
        colors[i] = missing
        vertex = edges[i]._other(vertex)
        last = i
        missing, wanted = wanted, missing


def _extend(
    edges: List[UndirectedEdge],
    rows: List[List[Int]],
    mut colors: List[Int],
    i: Int,
    c: Int,
    center_colors: List[Int],
    mut used: List[Bool],
    mut fan: List[Int],
    mut candidates: List[Int],
) -> Int:
    var center = edges[i].u
    var leaf = edges[i].v
    # Try a common missing color before building a fan.
    _mark(rows[leaf], colors, used, True)
    var common = c
    while common < len(used) and (
        used[common] or center_colors[common] == center
    ):
        common += 1
    _mark(rows[leaf], colors, used, False)
    if common < len(used):
        colors[i] = common
        return common

    fan.clear()
    fan.append(i)
    candidates.clear()
    for j in rows[center]:
        if colors[j] >= 0:
            candidates.append(j)
    var d: Int
    while True:
        _mark(rows[leaf], colors, used, True)
        var k = 0
        # The candidate colors are distinct at the center. Charge
        # each failed probe to a different edge incident to this leaf.
        while k < len(candidates) and used[colors[candidates[k]]]:
            k += 1
        if k == len(candidates):
            d = _missing(used)
            _mark(rows[leaf], colors, used, False)
            break
        _mark(rows[leaf], colors, used, False)
        var next = candidates[k]
        var last = candidates.pop()
        if k < len(candidates):
            candidates[k] = last
        fan.append(next)
        leaf = edges[next]._other(center)

    _interchange(edges, rows, colors, center, c, d)
    # Now d is missing at the center. The first fan leaf missing d
    # terminates a still-valid fan prefix. Shift each color left once.
    var stop = 0
    while _with_color(rows[edges[fan[stop]]._other(center)], colors, d) >= 0:
        stop += 1
    for j in range(stop):
        colors[fan[j]] = colors[fan[j + 1]]
    colors[fan[stop]] = d
    # The interchange replaces d by c at the center when d was
    # present, then the fan restores d. If d was free already the
    # interchange is empty and the center gains d directly.
    return c if center_colors[d] == center else d


def edge_coloring(g: SimpleUndirectedGraph) raises -> EdgeColoring:
    """Assign distinct colors at each vertex using at most max_degree+1.

    Borrow g unchanged. An edgeless graph has zero colors. The result
    need not minimize color count. O(1+V+E²) worst-case total time,
    O(1+V+E) space including results. No recursion or dense V² table.
    """
    var n = g.vertex_count()
    var edges = List[UndirectedEdge](capacity=g.edge_count())
    var peak = 0
    for u in range(n):
        var neighbors = g.neighbors(u)
        peak = max(peak, len(neighbors))
        for v in neighbors:
            if u < v:
                edges.append(UndirectedEdge(u, v))
    var rows = _incidence(n, edges)
    var colors = List[Int](length=len(edges), fill=-1)
    var used = List[Bool](length=peak + 1, fill=False)
    var fan = List[Int](capacity=peak)
    var candidates = List[Int](capacity=peak)
    var at_center = List[Int](length=peak + 1, fill=-1)
    var center = -1
    var first = 0
    for i in range(len(edges)):
        # Edges are grouped by their lesser endpoint. The set at one
        # center only grows, even when a fan changes individual labels.
        if center != edges[i].u:
            center = edges[i].u
            first = 0
            for j in rows[center]:
                if colors[j] >= 0:
                    at_center[colors[j]] = center
        while at_center[first] == center:
            first += 1
        var gained = _extend(
            edges, rows, colors, i, first, at_center, used, fan, candidates
        )
        at_center[gained] = center
    var count = 0
    for c in colors:
        count = max(count, c + 1)
    return EdgeColoring(edges^, colors^, count)
