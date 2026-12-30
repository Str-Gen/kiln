"""Read graph-wide defaults and override one record."""
from datastructures import read_graphml, GraphMLScope


def main() raises:
    var doc = read_graphml[16](
        "<graphml><key id='d' for='node' attr.type='int' attr.name='level'>"
        "<default>0</default></key><graph edgedefault='directed'>"
        "<node id='a'/><node id='b'><data key='d'>3</data></node>"
        "<edge source='b' target='a'/></graph></graphml>"
    )
    for v in range(len(doc.topology().nodes())):
        print(
            doc.topology().nodes()[v],
            doc.value(GraphMLScope.node, v, "d").value(),
        )
