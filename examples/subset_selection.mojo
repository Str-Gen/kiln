"""Select a valuable subset subject to a weight limit using a finite penalty."""
from datastructures import (
    BinaryObjective,
    DynamicBitSet,
    binary_genetic_algorithm,
)


@fieldwise_init
struct Knapsack(BinaryObjective):
    var weights: List[Int]
    var values: List[Int]
    var capacity: Int

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        var weight = 0
        var value = 0
        for i in range(len(candidate)):
            if candidate.test(i):
                weight += self.weights[i]
                value += self.values[i]
        if weight > self.capacity:
            return Float64(1000 + weight - self.capacity)
        return -Float64(value)


def main() raises:
    var objective = Knapsack([2, 3, 4, 5, 9], [3, 4, 5, 8, 10], 10)
    var result = binary_genetic_algorithm(
        objective, 5, seed=42, max_evaluations=1000
    )
    print("Selected item indices:")
    for i in range(len(result.candidate)):
        if result.candidate.test(i):
            print(i)
    print("Value:", -result.score, "evaluations:", result.evaluations)
