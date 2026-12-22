"""Iterative Kosaraju SCC decomposition; CLRS fourth edition §20.5."""

from .graph import AdjacencyListGraph, DirectedGraph, _MAX_VERTICES, _MAX_EDGES
from .graph_algorithms import depth_first_search


@fieldwise_init
struct SCCResult(Copyable, Movable):
    """Owned partition and simple condensation DAG; no borrowed references.

    component_ids[v] indexes components, whose rows partition [0,V).
    Every condensation edge points from a smaller to a larger component ID.
    Rows contain no duplicate edges or self-loops. Empty input gives empty
    lists and a zero-vertex DAG. Results are deterministic for fixed graph order,
    not canonical across edge reorderings. Public fields are owner-editable;
    invariants hold before caller edits. Copy/storage O(V+E+1), move O(1).
    """

    var component_ids: List[Int]
    var components: List[List[Int]]
    var condensation: AdjacencyListGraph


def strongly_connected_components[
    G: DirectedGraph
](graph: G) raises -> SCCResult:
    """Borrow graph and return SCCs in source-to-sink topological order.

    Require the DirectedGraph laws, including valid dense neighbor IDs and O(1)
    access. Loops, duplicates and disconnected vertices are supported. Iterative
    traversals avoid call-stack depth limits. O(V+E+1) worst-case total time and
    auxiliary/output storage, including transpose and deduplicated condensation.
    Does not mutate graph; returned storage survives graph mutation/destruction.
    Unrepresentable graph buffers raise; allocation follows stdlib behavior.
    """
    var n = graph.vertex_count()
    # A DirectedGraph need not own explicit rows. Reject an unrepresentable
    # transpose before allocating it or enumerating any implicit neighbors.
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid SCC vertex count")
    var edges = 0
    for v in range(n):
        var degree = graph.out_degree(v)
        if degree < 0 or degree > _MAX_EDGES - edges:
            raise Error("invalid SCC edge count")
        edges += degree
    var transpose = AdjacencyListGraph(n)
    for vertex in range(n):
        for edge in range(graph.out_degree(vertex)):
            transpose.add_edge(graph.neighbor_at(vertex, edge), vertex)
    var traversal = depth_first_search(graph)
    var ids = List[Int](length=n, fill=-1)
    var groups = List[List[Int]](capacity=n)
    var stack = List[Int](capacity=n)
    for i in range(n - 1, -1, -1):
        var root = traversal.finish_order[i]
        if ids[root] != -1:
            continue
        var component = len(groups)
        var members = List[Int]()
        ids[root] = component
        stack.append(root)
        while len(stack) != 0:
            var vertex = stack.pop()
            members.append(vertex)
            for neighbor in transpose.neighbors(vertex):
                if ids[neighbor] == -1:
                    ids[neighbor] = component
                    stack.append(neighbor)
        groups.append(members^)
    var dag = AdjacencyListGraph(len(groups))
    var seen = List[Int](length=len(groups), fill=-1)
    for component in range(len(groups)):
        # Group sources together so one stamp per destination deduplicates edges.
        for vertex in groups[component]:
            for edge in range(graph.out_degree(vertex)):
                var destination = ids[graph.neighbor_at(vertex, edge)]
                if destination != component and seen[destination] != component:
                    seen[destination] = component
                    dag.add_edge(component, destination)
    return SCCResult(ids^, groups^, dag^)
