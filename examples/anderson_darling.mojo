from datastructures import NormalDistribution, anderson_darling_normal


def main() raises:
    var observations: List[Float64] = [0.2, 0.7, -1.3, -0.5, 1.1]
    print(anderson_darling_normal[4](observations))
    print(anderson_darling_normal[4](observations, NormalDistribution()))
