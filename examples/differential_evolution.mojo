"""Fit y = slope*x + intercept with a bounded, seeded search."""
from datastructures import ContinuousObjective, differential_evolution


@fieldwise_init
struct LineFit(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var error = Float64(0)
        for i in range(6):
            var observed = 2.5 * Float64(i) - 1.0
            var residual = x[0] * Float64(i) + x[1] - observed
            error += residual * residual
        return error


def main() raises:
    var objective = LineFit()
    var lower: List[Float64] = [-5.0, -5.0]
    var upper: List[Float64] = [5.0, 5.0]
    var result = differential_evolution(
        objective,
        lower,
        upper,
        seed=42,
        max_evaluations=8000,
        target_score=Float64(1e-12),
    )
    print("slope:", result.candidate[0], "intercept:", result.candidate[1])
    print("score:", result.score, "evaluations:", result.evaluations)
    print("termination:", result.termination)
