from datastructures import read_graphviz


def main() raises:
    var doc = read_graphviz("digraph { a:out -> b:in:n -> c }", ports=True)
    ref edge = doc.topology.edge(0)
    print(
        edge.source_port.value().name, edge.target_port.value().compass.value()
    )
