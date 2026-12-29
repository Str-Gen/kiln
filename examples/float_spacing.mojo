from datastructures import float_spacing, float_spacing_many


def main() raises:
    print(float_spacing(-1))
    var values: List[Float64] = [0, 0.5, 1, 2, Float64.max_finite]
    print(float_spacing_many[4](values))
