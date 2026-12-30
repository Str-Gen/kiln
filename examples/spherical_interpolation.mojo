"""Five evenly spaced locations crossing the dateline."""
from datastructures import SphericalPoint, GreatCircleArc


def main() raises:
    var arc = GreatCircleArc(
        SphericalPoint(139.7, 35.7), SphericalPoint(-122.4, 37.8)
    )
    var times: List[Float64] = [0, 0.25, 0.5, 0.75, 1]
    var points = arc.sample[4](times)
    for point in points:
        print(point.longitude(), point.latitude())
