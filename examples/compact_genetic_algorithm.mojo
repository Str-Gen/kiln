"""Learn a bit-selection model for OneMax (minimize negative cardinality)."""
from datastructures import (
    CompactGAObjective,
    DynamicBitSet,
    compact_genetic_algorithm,
)


@fieldwise_init
struct OneMax(CompactGAObjective):
    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        return -Float64(candidate.count())


def main() raises:
    var objective = OneMax()
    var result = compact_genetic_algorithm(
        objective,
        32,
        seed=7,
        max_evaluations=4000,
        virtual_population_size=50,
        probability_margin=1.0 / 32.0,
        target_score=-32.0,
    )
    print("selected bits:", result.candidate.count())
    print("score:", result.score)
    print("evaluations:", result.evaluations)
    print("completed pairs:", result.iterations)
    print("termination:", result.termination)
    print("first-bit probability:", result.probabilities[0])
