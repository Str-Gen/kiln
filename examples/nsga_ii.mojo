"""Minimize x² and (x-4)² on integer genomes with seeded variation."""
from datastructures import NSGAProblem, nsga_ii


struct Tradeoff(NSGAProblem):
    comptime Genome = Int

    def __init__(out self):
        pass

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        return [Float64(x * x), Float64((x - 4) * (x - 4))]

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        # Midpoint crossover plus a small integer mutation, repaired to bounds.
        return max(-4, min(8, (a + b) // 2 + Int(seed % 3) - 1))


def main() raises:
    var problem = Tradeoff()
    var initial: List[Int] = [-4, -2, 0, 2, 4, 6, 8]
    var result = nsga_ii(
        problem, initial, objective_count=2, seed=42, max_evaluations=140
    )
    print("evaluations:", result.evaluations)
    for i in range(len(result.population)):
        if result.ranking.ranks[i] == 0:
            print(
                result.population[i], result.scores[i][0], result.scores[i][1]
            )
