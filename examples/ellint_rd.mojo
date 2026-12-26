from datastructures import ellint_rf, ellint_rd


def main() raises:
    var m = Float64(0.25)
    print(ellint_rf(0, 1 - m, 1) - m * ellint_rd(0, 1 - m, 1) / 3)
