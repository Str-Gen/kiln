"""Unsupported widths are rejected even with nothing to gather."""
from datastructures import GraphCopy


def main() raises:
    var g = GraphCopy()
    _ = g.vertex_properties[3](List[Int]())
