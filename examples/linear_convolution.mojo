"""Multiply polynomials stored in ascending powers."""

from datastructures import ConvolutionPlan, linear_convolution


def main() raises:
    var a: List[Float64] = [1, 2, 1]
    var b: List[Float64] = [1, -1]
    print(linear_convolution(a, b))
    var plan = ConvolutionPlan(5)
    print(plan.apply(a, a))
    print(plan.apply(b, b))
