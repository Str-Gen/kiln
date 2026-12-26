"""Keep a log and a sign when the magnitude is out of range."""
from datastructures import signed_log_gamma, gamma_delta_ratio, gamma_ratio_many


def main() raises:
    var g = signed_log_gamma(-0.5)
    print(g.log_abs, g.sign)
    print(gamma_delta_ratio(1e40, 0.5))
    var a: List[Float64] = [5, 6, 7, 9, 10]
    var b: List[Float64] = [4, 5, 6, 8, 9]
    print(gamma_ratio_many[4](a, b))
