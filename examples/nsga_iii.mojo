"""Four-objective integer tradeoffs with fixed normalized-space directions."""
from datastructures import NSGAProblem, nsga_iii


struct Tradeoff(NSGAProblem):
    comptime Genome = Int

    def __init__(out self):
        pass

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        var scores = List[Float64]()
        for center in range(-6, 7, 4):
            scores.append(Float64((x - center) * (x - center)))
        return scores^

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        return max(-8, min(8, (a + b) // 2 + Int(seed % 5) - 2))


def main() raises:
    var problem = Tradeoff()
    var initial: List[Int] = [-8, -6, -4, -2, 0, 2, 4, 6, 8]
    var directions: List[List[Float64]] = [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
        [1.0, 1.0, 1.0, 1.0],
    ]
    var result = nsga_iii(
        problem,
        initial,
        directions,
        objective_count=4,
        seed=42,
        max_evaluations=180,
    )
    print(
        "evaluations:", result.evaluations, "generations:", result.generations
    )
    for i in range(len(result.population)):
        print("genome:", result.population[i], "rank:", result.ranking.ranks[i])
