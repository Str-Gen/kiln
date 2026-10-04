"""Fit two correlated continuous parameters with a full covariance search."""
from datastructures import ContinuousObjective, cma_es


@fieldwise_init
struct CorrelatedBowl(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var along = x[0] + x[1] - 3
        var across = x[0] - x[1] - 1
        return along * along + 1000 * across * across


def main() raises:
    var objective = CorrelatedBowl()
    var mean: List[Float64] = [-3.0, 4.0]
    var result = cma_es(
        objective,
        mean,
        sigma=2.0,
        seed=42,
        max_evaluations=4000,
        target_score=1e-12,
    )
    print("Best point:", result.candidate)
    print("Score:", result.score)
    print("Evaluations:", result.evaluations, result.termination)
