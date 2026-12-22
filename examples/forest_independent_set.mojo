from datastructures import forest_independent_set


def main() raises:
    var result = forest_independent_set([-1, 0, 1, 1, -1], [4, 7, 5, 6, -3])
    print(Int(result.weight), result.vertices)
