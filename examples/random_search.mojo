from datastructures import ContinuousObjective, random_search


@fieldwise_init
struct Distance(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        return x[0] * x[0] + x[1] * x[1]


def main() raises:
    var f = Distance()
    var lo: List[Float64] = [-1, -1]
    var hi: List[Float64] = [1, 1]
    var result = random_search(f, lo, hi, max_evaluations=128, seed=123)
    print(result.candidate, result.score)
