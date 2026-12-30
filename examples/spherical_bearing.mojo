"""Report course changes along a route crossing the North Atlantic."""
from std.math import pi
from datastructures import SphericalPoint


def main() raises:
    var a = SphericalPoint(-73.7781, 40.6413)
    var b = SphericalPoint(-0.4543, 51.47)
    var degrees = 180 / Float64(pi)
    print("depart", a.initial_bearing(b) * degrees, "degrees")
    print("arrive", a.final_bearing(b) * degrees, "degrees")
