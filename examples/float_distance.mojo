from datastructures import float_advance, float_distance, float_distance_many


def main() raises:
    var steps = float_distance(-Float64.max_finite, Float64.max_finite)
    print(steps, float_advance(-Float64.max_finite, steps))
    var a: List[Float64] = [1, -0.0, 2]
    var b: List[Float64] = [2, 0.0, 1]
    print(float_distance_many[4](a, b))
