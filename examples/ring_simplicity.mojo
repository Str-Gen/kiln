"""Check a fence for crossings and report its conflicting edges."""
from datastructures import IntPoint, ring_simplicity


def main() raises:
    comptime P = IntPoint
    var ring: List[P] = [P(0, 0), P(4, 4), P(0, 4), P(4, 0)]
    var check = ring_simplicity(ring)
    if not check.simple:
        print("conflict", check.first_edge, check.second_edge)
    ring.swap_elements(1, 2)
    print("simple", ring_simplicity(ring).simple)
