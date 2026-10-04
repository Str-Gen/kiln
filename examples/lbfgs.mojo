"""Fit a smooth quadratic using an analytic gradient."""
from datastructures import DifferentiableObjective, lbfgs


@fieldwise_init
struct Quadratic(DifferentiableObjective):
    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        var a = x[0] - 3
        var b = x[1] + 2
        var gradient: List[Float64] = [2 * a, 20 * b]
        return a * a + 10 * b * b, gradient^


def main() raises:
    var objective = Quadratic()
    var initial: List[Float64] = [0, 0]
    var result = lbfgs(objective, initial)
    print(result.termination, result.candidate, result.score)
