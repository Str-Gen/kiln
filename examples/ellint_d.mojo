from datastructures import ellint_d, ellint_d_many


def main() raises:
    var moduli: List[Float64] = [0, 0.5, 0.75]
    var angles: List[Float64] = [0.125, -0.5, 2.25]
    print("Complete D", ellint_d_many[4](moduli))
    print("Incomplete D", ellint_d_many[4](moduli, angles))
    print("Small angle", ellint_d(0, 1e-6))
