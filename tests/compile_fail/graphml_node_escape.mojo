"""A lexical ID cannot outlive its node index."""
from datastructures import GraphMLNodes, read_property_xml


def main() raises:
    var tree = read_property_xml(
        "<graphml><graph><node id='v'/></graph></graphml>"
    )
    var nodes = GraphMLNodes(tree)
    ref name = nodes[0]
    nodes = GraphMLNodes(tree)
    print(name)
