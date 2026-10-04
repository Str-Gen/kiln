"""Spend a small evaluation budget on a bounded calibration objective."""
from datastructures import ContinuousObjective, bayesian_optimization


@fieldwise_init
struct Calibration(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        # Replace with the expensive deterministic simulation or experiment.
        return (x[0] - 0.37) ** 2 + (x[1] + 0.2) ** 2


def main() raises:
    var objective = Calibration()
    var lower: List[Float64] = [-1.0, -1.0]
    var upper: List[Float64] = [1.0, 1.0]
    var result = bayesian_optimization(
        objective,
        lower,
        upper,
        seed=42,
        max_evaluations=25,
        acquisition_evaluations=600,
    )
    print("candidate:", result.candidate)
    print("score:", result.score, "expensive evaluations:", result.evaluations)
