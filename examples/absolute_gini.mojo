from datastructures import absolute_gini, sample_absolute_gini


def main() raises:
    var signal: List[Float64] = [0, -4, 0, 0]
    print(absolute_gini(signal), sample_absolute_gini(signal))
