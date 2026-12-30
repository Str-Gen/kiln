"""Resolve a forward reference and materialize an adjacency list."""
from datastructures import GraphMLTopology, read_property_xml


def main() raises:
    var t = read_property_xml(
        "<graphml><graph edgedefault='directed'>"
        "<edge source='b' target='a'/><node id='a'/><node id='b'/>"
        "</graph></graphml>"
    )
    var input = GraphMLTopology(t)
    var graph = input.adjacency()
    print(input.nodes()[1], graph.neighbor_at(1, 0))
