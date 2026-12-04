"""Use NEAT variation with NSGA-II error/complexity selection."""
from datastructures.neat import (
    NEATGenome,
    NEATInnovationTracker,
    neat_crossover,
    neat_species,
)
from datastructures.nsga_ii import NSGAProblem, nsga_ii


struct BrainProblem(NSGAProblem):
    comptime Genome = NEATGenome
    var history: NEATInnovationTracker

    def __init__(out self) raises:
        self.history = NEATInnovationTracker(1, 1)

    def evaluate(mut self, genome: NEATGenome) raises -> List[Float64]:
        var error: Float64 = 0
        for i in range(-2, 3):
            var x = Float64(i) * 0.25
            var delta = genome.activate([x], 4)[0] - x
            error += delta * delta
        var enabled = 0
        for gene in genome.connections_view():
            enabled += Int(gene.enabled)
        return [error, Float64(enabled)]

    def breed(
        mut self, a: NEATGenome, b: NEATGenome, seed: UInt64
    ) raises -> NEATGenome:
        # NSGA-II parents do not supply scalar fitness: use symmetric inheritance.
        var child = neat_crossover(a, b, seed=seed, equal_fitness=True)
        child.mutate_weights(seed ^ 0x9E3779B97F4A7C15, 0.25)
        var genes = child.connections_view()
        if seed % 5 == 0 and len(genes) > 0:
            var innovation = genes[Int(seed % UInt64(len(genes)))].innovation
            _ = self.history.split_connection(child, innovation)
        elif seed % 5 == 1:
            var nodes = child.nodes_view()
            var source = nodes[Int(seed % UInt64(len(nodes)))]
            _ = self.history.add_connection(child, source, 2, 0.1)
        return child^


def main() raises:
    var problem = BrainProblem()
    var population = List[NEATGenome]()
    for i in range(12):
        var genome = problem.history.minimal()
        _ = problem.history.add_connection(genome, 0, 2, Float64(i) * 0.2)
        population.append(genome^)
    var result = nsga_ii(
        problem, population, objective_count=2, seed=42, max_evaluations=120
    )
    var species = neat_species(result.population, 2.0)
    print("evaluations:", result.evaluations)
    for i in range(len(result.population)):
        if result.ranking.ranks[i] == 0:
            print(
                "Pareto brain:",
                i,
                "error:",
                result.scores[i][0],
                "edges:",
                result.scores[i][1],
                "species:",
                species[i],
            )
