from datastructures import cardinal_b_spline, cardinal_b_spline_many


def main() raises:
    print(cardinal_b_spline[3](0))
    print(cardinal_b_spline[3, 1](1))
    var x: List[Float64] = [-1, -0.5, 0, 0.5, 1]
    print(cardinal_b_spline_many[3, 2, 4](x))
