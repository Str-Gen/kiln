from datastructures import float_advance, float_advance_many


def main() raises:
    print(float_advance(1, -2))
    var values: List[Float64] = [-1, 0, 1]
    var jumps: List[Int128] = [1, -1, 3]
    print(float_advance_many[4](values, jumps))
