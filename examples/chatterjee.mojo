from datastructures import chatterjee_correlation, chatterjee_correlation_mnn


def main() raises:
    var x: List[Float64] = [-2, -1, 0, 1, 2]
    var y: List[Float64] = [4, 1, 0, 1, 4]
    print(chatterjee_correlation[4](x, y))
    print(chatterjee_correlation[4](y, x))
    print(chatterjee_correlation_mnn[2](y, x, 2))
