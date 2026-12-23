"""Keep a segment's endpoints inside a closed viewport."""
from datastructures import IntPoint, clip_segment


def main() raises:
    comptime P = IntPoint
    if case .some(hit) = clip_segment(P(-1, 0), P(5, 2), P(0, 0), P(3, 2)):
        for p in [hit.start, hit.end]:
            print(p.x, p.y, "over", p.denominator)
