"""Look up a typed GraphML default by its external name."""
from datastructures import read_property_xml, GraphMLKeys, GraphMLScope


def main() raises:
    var tree = read_property_xml(
        "<graphml><key id='d' for='node' attr.name='level' attr.type='int'>"
        "<default>7</default></key></graphml>"
    )
    var keys = GraphMLKeys(tree)
    ref key = keys[keys.index("d").value()]
    print(key.name, key.accepts(GraphMLScope.node), key.default_value.value())
