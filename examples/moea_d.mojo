"""Two-objective integer tradeoffs, one incumbent per weight vector."""
from datastructures import NSGAProblem, moea_d
from std.math import clamp


struct Tradeoff(NSGAProblem):
    comptime Genome = Int

    def __init__(out self):
        pass

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        return [Float64(x * x), Float64((x - 10) * (x - 10))]

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        return clamp((a + b) // 2 + Int(seed % 5) - 2, 0, 10)


def main() raises:
    var problem = Tradeoff()
    var initial: List[Int] = [0, 2, 5, 8, 10]
    var weights: List[List[Float64]] = [
        [1.0, 0.0],
        [0.75, 0.25],
        [0.5, 0.5],
        [0.25, 0.75],
        [0.0, 1.0],
    ]
    var result = moea_d(
        problem,
        initial,
        weights,
        objective_count=2,
        neighborhood_size=3,
        seed=42,
        max_evaluations=205,
    )
    print("evaluations:", result.evaluations, "sweeps:", result.generations)
    for i in range(len(initial)):
        print(
            "subproblem:",
            i,
            "genome:",
            result.population[i],
            "scores:",
            result.scores[i],
        )
