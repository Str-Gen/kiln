from datastructures import weighted_moment


def main() raises:
    var x: List[Float64] = [-1, 0, 2, 5]
    var weights: List[Float64] = [2, 3, 1, 0]
    print(weighted_moment[3, 4](x, weights))
