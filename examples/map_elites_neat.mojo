"""Illuminate recurrent NEAT networks by their responses to -1 and +1."""
from datastructures import (
    MAPElitesEvaluation,
    MAPElitesGrid,
    MAPElitesProblem,
    NEATGenome,
    NEATInnovationTracker,
    map_elites,
)


struct ResponseProblem(MAPElitesProblem):
    comptime Genome = NEATGenome
    var history: NEATInnovationTracker

    def __init__(out self) raises:
        self.history = NEATInnovationTracker(1, 1)

    def evaluate(mut self, genome: NEATGenome) raises -> MAPElitesEvaluation:
        var error: Float64 = 0
        for i in range(-4, 5):
            var x = Float64(i) / 4
            var delta = genome.activate([x], 4)[0] - x
            error += delta * delta
        # Behavior is measured separately from the scalar quality objective.
        var left = genome.activate([-1.0], 4)[0]
        var right = genome.activate([1.0], 4)[0]
        return MAPElitesEvaluation(-error, [left, right])

    def mutate(mut self, parent: NEATGenome, seed: UInt64) raises -> NEATGenome:
        var child = parent.copy()
        child.mutate_weights(seed, 0.5)
        var genes = child.connections_view()
        if seed % 4 == 0 and len(genes) > 0:
            var index = Int((seed >> 8) % UInt64(len(genes)))
            var innovation = genes[index].innovation
            _ = self.history.split_connection(child, innovation)
        elif seed % 4 == 1:
            var nodes = child.nodes_view()
            var source = nodes[Int((seed >> 8) % UInt64(len(nodes)))]
            # Includes recurrent output/hidden sources and the constant bias.
            _ = self.history.add_connection(child, source, 2, 0.25)
        return child^


def main() raises:
    var problem = ResponseProblem()
    var seeds = List[NEATGenome]()
    for i in range(-3, 4):
        var genome = problem.history.minimal()
        _ = problem.history.add_connection(genome, 0, 2, Float64(i))
        _ = problem.history.add_connection(genome, 1, 2, 0)
        seeds.append(genome^)
    var grid = MAPElitesGrid([-1.0, -1.0], [1.0, 1.0], [8, 8])
    var result = map_elites(problem, grid, seeds, seed=42, max_evaluations=500)
    print("evaluations:", result.evaluations)
    print("occupied cells:", result.archive.size(), "of", grid.cell_count())
    print("coverage:", result.archive.coverage())
    for cell in result.archive.occupied_cells():
        ref elite = result.archive.elite_ref(cell)
        print(
            "cell:",
            cell,
            "fitness:",
            elite.fitness,
            "responses:",
            elite.descriptor[0],
            elite.descriptor[1],
            "nodes:",
            len(elite.genome.nodes_view()),
        )
