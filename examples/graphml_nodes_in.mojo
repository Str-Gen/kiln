"""Retain graph-local source order for opaque node identifiers."""
from datastructures import GraphMLNodes, read_property_xml


def main() raises:
    var tree = read_property_xml(
        "<graphml><graph edgedefault='directed'><node id='z'/>"
        "<node id='n3'/></graph></graphml>"
    )
    var nodes = GraphMLNodes(tree)
    print(nodes[0], nodes.index("n3").value())
