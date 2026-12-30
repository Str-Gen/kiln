"""Render a literal path and a second line inside a quoted label."""
from datastructures import write_graphviz_label


def main() raises:
    var out = String("digraph G {\n0[label=")
    write_graphviz_label(out, 'job "A"\nC:\\New')
    out.write("];\n}\n")
    print(out, end="")
