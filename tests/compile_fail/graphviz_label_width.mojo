"""A graph label scan requires a supported power-of-two width."""
from datastructures import write_graphviz_label


def main() raises:
    var out = String()
    write_graphviz_label[3](out, "bad")
