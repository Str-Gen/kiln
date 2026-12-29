from datastructures import agm, agm_many


def main() raises:
    print(agm(1, 0.5))
    var a: List[Float64] = [1, 0, Float64.max_finite]
    var b: List[Float64] = [4, 5, 1e-300]
    print(agm_many[4](a, b))
