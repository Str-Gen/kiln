"""Pool two periods and report the average shortfall below a target."""
from datastructures import ThresholdTail


def main() raises:
    var a = ThresholdTail[False](10)
    var b = a.copy()
    var first: List[Float64] = [10, 12, 8, 7]
    var second: List[Float64] = [6, 10, 11]
    a.update_all(first)
    b.update_all(second)
    a.merge(b)
    print("conditional mean", a.conditional_mean())
    print("mean shortfall", a.mean_excess())
    print("variance", a.excess_variance())
