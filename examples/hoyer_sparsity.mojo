from datastructures import hoyer_sparsity


def main() raises:
    var signal: List[Float64] = [0, 2, 0, 0, -1]
    print(hoyer_sparsity[4](signal))
