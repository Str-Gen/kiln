"""Track every objective evaluation without retaining the solver history."""

from datastructures import (
    ContinuousObjective,
    RunningStats,
    differential_evolution,
)


@fieldwise_init
struct Fit(ContinuousObjective):
    var losses: RunningStats

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var error = x[0] - 3.0
        var loss = error * error
        self.losses.update(loss)
        return loss


def main() raises:
    var fit = Fit(RunningStats())
    var result = differential_evolution(
        fit, [-5.0], [5.0], seed=42, max_evaluations=400
    )
    print("evaluations", fit.losses.count(), "best", result.score)
    print("mean loss", fit.losses.mean())
    print("population variance", fit.losses.population_variance())
