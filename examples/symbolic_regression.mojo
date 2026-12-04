"""Fit y=x*x+x with arithmetic expression-tree genetic programming."""
from datastructures import ExpressionTree, GPObjective, genetic_programming


@fieldwise_init
struct PolynomialFit(GPObjective):
    def evaluate(mut self, candidate: ExpressionTree) raises -> Float64:
        var loss = Float64(0)
        for i in range(-5, 6):
            var x = Float64(i) / 2
            var inputs: List[Float64] = [x]
            var error = candidate.evaluate(inputs) - (x * x + x)
            # Finite cap also makes large protected-expression outputs harmless.
            loss += min(error * error, Float64(1e100))
        return loss / 11


def main() raises:
    var objective = PolynomialFit()
    var result = genetic_programming(
        objective,
        1,
        seed=42,
        max_evaluations=5000,
        population_size=80,
        max_nodes=63,
        max_depth=6,
        target_score=Float64(0),
    )
    print("Mean squared error:", result.score)
    print(
        "Evaluations:", result.evaluations, "termination:", result.termination
    )
    print("Prefix tokens (operation, constant, variable index):")
    for node in result.candidate.nodes_view():
        print(node.operation, node.value, node.variable)
    var held_out: List[Float64] = [1.25]
    print("Prediction at x=1.25:", result.candidate.evaluate(held_out))
