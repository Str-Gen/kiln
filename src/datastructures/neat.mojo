"""Scalar NEAT genome operators, independent of selection; see docs/neat.md."""

from std.collections import ImmSpan, Span
from std.math import isfinite, tanh
from ._optimization_random import _OptimizationRandom


@fieldwise_init
struct NEATConnection(Copyable, Movable):
    """Owned connection snapshot; innovation and endpoints are historical IDs.
    """

    var innovation: Int
    var source: Int
    var target: Int
    var weight: Float64
    var enabled: Bool


struct NEATGenome(Copyable, Movable):
    """Owning recurrent genome. Create through NEATInnovationTracker.minimal.

    Private storage must not be edited. Copy O(V+E), move O(1); snapshots own
    their storage. Read-only views borrow the genome. All related genomes must
    use one shared innovation tracker.
    """

    var _inputs: Int
    var _outputs: Int
    var _nodes: List[Int]
    var _genes: List[NEATConnection]

    def __init__(out self, inputs: Int, outputs: Int) raises:
        """Create a disconnected genome; require inputs>=0, outputs>=1. O(V)."""
        _validate_dimensions(inputs, outputs)
        self._inputs = inputs
        self._outputs = outputs
        self._nodes = List[Int]()
        self._genes = List[NEATConnection]()
        for i in range(inputs + outputs + 1):
            self._nodes.append(i)

    def nodes(self) -> List[Int]:
        """Return owned node IDs in state order, O(V). Inputs, bias, outputs first.
        """
        return self._nodes.copy()

    def connections(self) -> List[NEATConnection]:
        """Return owned genes sorted by innovation, including disabled ones; O(E).
        """
        return self._genes.copy()

    def nodes_view(self) -> ImmSpan[Int, origin_of(self._nodes[0])]:
        """Borrow node IDs in state order in O(1), tied to the genome's origin.
        """
        return self._nodes[:]

    def connections_view(
        self,
    ) -> ImmSpan[NEATConnection, origin_of(self._genes[0])]:
        """Borrow all genes in innovation order in O(1), tied to the genome."""
        return self._genes[:]

    def set_weight(mut self, innovation: Int, weight: Float64) raises:
        """Set a finite weight by ID, O(E); missing ID/nonfinite raises unchanged.
        """
        if not isfinite(weight):
            raise Error("weight must be finite")
        for ref gene in self._genes:
            if gene.innovation == innovation:
                gene.weight = weight
                return
        raise Error("unknown connection innovation")

    def mutate_weights(mut self, seed: UInt64, scale: Float64) raises:
        """Add independent uniform [-scale,scale) noise to every gene, O(E).

        Includes disabled genes. Finite nonnegative scale required; arithmetic
        overflow raises without changing the genome. Same seed replays draws.
        """
        if not isfinite(scale) or scale < 0:
            raise Error("scale must be finite and nonnegative")
        var rng = _OptimizationRandom(seed)
        var genes = self._genes.copy()
        for ref gene in genes:
            gene.weight += (rng.unit() * 2 - 1) * scale
            if not isfinite(gene.weight):
                raise Error("weight mutation overflow")
        self._genes = genes^

    def activate(
        self, inputs: List[Float64], steps: Int = 1
    ) raises -> List[Float64]:
        """Run synchronous activation against a borrowed list of input values.
        """
        return self.activate(Span(inputs), steps)

    def activate(
        self, inputs: ImmSpan[Float64, _], steps: Int = 1
    ) raises -> List[Float64]:
        """Reset state, clamp inputs/bias, and run synchronous tanh updates.

        Require finite inputs of the configured length and steps>=1. Outputs
        start at zero; each tick reads the preceding tick, including recurrent
        edges. Return owned outputs; no mutation. Nonfinite sums raise.
        O(V+E*V + steps*(V+E)) time, O(V+E) auxiliary space.
        """
        if len(inputs) != self._inputs or steps < 1:
            raise Error("wrong input count or nonpositive steps")
        var state = List[Float64](length=len(self._nodes), fill=0)
        for i in range(self._inputs):
            if not isfinite(inputs[i]):
                raise Error("inputs must be finite")
            state[i] = inputs[i]
        state[self._inputs] = 1
        var sources = List[Int]()
        var targets = List[Int]()
        for gene in self._genes:
            sources.append(_node_index(self, gene.source))
            targets.append(_node_index(self, gene.target))
        for _ in range(steps):
            var following = List[Float64](length=len(state), fill=0)
            for i in range(self._inputs + 1):
                following[i] = state[i]
            for i in range(len(self._genes)):
                if self._genes[i].enabled:
                    following[targets[i]] += (
                        state[sources[i]] * self._genes[i].weight
                    )
                    if not isfinite(following[targets[i]]):
                        raise Error("network accumulation overflow")
            for i in range(self._inputs + 1, len(state)):
                following[i] = tanh(following[i])
            state = following^
        var outputs = List[Float64]()
        for i in range(self._outputs):
            outputs.append(state[self._inputs + 1 + i])
        return outputs^


def _validate_dimensions(inputs: Int, outputs: Int) raises:
    if inputs < 0 or outputs < 1 or inputs > Int.max - outputs - 1:
        raise Error("invalid network dimensions")


def _node_index(genome: NEATGenome, node: Int) raises -> Int:
    for i in range(len(genome._nodes)):
        if genome._nodes[i] == node:
            return i
    raise Error("unknown node")


def _insert_gene(mut genome: NEATGenome, var gene: NEATConnection):
    var position = 0
    while (
        position < len(genome._genes)
        and genome._genes[position].innovation < gene.innovation
    ):
        position += 1
    genome._genes.insert(position, gene^)


struct NEATInnovationTracker(Movable):
    """Run-local historical marking registry; never copy or reset mid-run.

    Persists endpoint innovations and split-node identities across generations
    (a documented variant of generation-local NEAT history). Storage O(H+S),
    H historical edges, S split events. No global state or foreign dependencies.
    """

    var _inputs: Int
    var _outputs: Int
    var _history: List[NEATConnection]
    var _split_edges: List[Int]
    var _split_nodes: List[Int]
    var _next_node: Int

    def __init__(out self, inputs: Int, outputs: Int) raises:
        """Require inputs>=0 and outputs>=1; O(1), initially no history."""
        _validate_dimensions(inputs, outputs)
        self._inputs = inputs
        self._outputs = outputs
        self._history = List[NEATConnection]()
        self._split_edges = List[Int]()
        self._split_nodes = List[Int]()
        self._next_node = inputs + outputs + 1

    def minimal(self) raises -> NEATGenome:
        """Create disconnected inputs, constant bias and outputs; O(inputs+outputs).
        """
        return NEATGenome(self._inputs, self._outputs)

    def _check(self, genome: NEATGenome) raises:
        if genome._inputs != self._inputs or genome._outputs != self._outputs:
            raise Error("network dimensions differ")
        for node in genome._nodes:
            if node < 0 or node >= self._next_node:
                raise Error("node not in tracker")
        for gene in genome._genes:
            if gene.innovation < 0 or gene.innovation >= len(self._history):
                raise Error("innovation not in tracker")
            var index = gene.innovation
            if (
                gene.source != self._history[index].source
                or gene.target != self._history[index].target
            ):
                raise Error("incompatible innovation history")

    def _innovation(mut self, source: Int, target: Int) -> Int:
        for gene in self._history:
            if gene.source == source and gene.target == target:
                return gene.innovation
        var innovation = len(self._history)
        self._history.append(
            NEATConnection(innovation, source, target, 0, False)
        )
        return innovation

    def add_connection(
        mut self,
        mut genome: NEATGenome,
        source: Int,
        target: Int,
        weight: Float64,
    ) raises -> Bool:
        """Add/re-enable an edge; allow recurrence and self-loops.

        Return false for an already enabled edge (weight unchanged). Existing
        disabled edges receive weight. Invalid IDs, input/bias targets or
        nonfinite weights raise before mutation. O(V+E+H) time, O(1) amortized
        added storage. Genome must belong to this shared tracker.
        """
        self._check(genome)
        _ = _node_index(genome, source)
        _ = _node_index(genome, target)
        if target <= self._inputs or not isfinite(weight):
            raise Error("invalid target or weight")
        for ref gene in genome._genes:
            if gene.source == source and gene.target == target:
                if gene.enabled:
                    return False
                gene.enabled = True
                gene.weight = weight
                return True
        var innovation = self._innovation(source, target)
        _insert_gene(
            genome, NEATConnection(innovation, source, target, weight, True)
        )
        return True

    def split_connection(
        mut self, mut genome: NEATGenome, innovation: Int
    ) raises -> Bool:
        """Disable edge, add hidden node and source->hidden->target with weights 1,w.

        Missing ID raises; disabled or previously split edge returns false.
        Repeated homologous splits in different genomes reuse all historical
        IDs. O(V+E+H+S) time; O(1) amortized added storage. With tanh/tick delay,
        splitting does not preserve the network function exactly.
        """
        self._check(genome)
        var index = -1
        for i in range(len(genome._genes)):
            if genome._genes[i].innovation == innovation:
                index = i
        if index < 0:
            raise Error("unknown connection innovation")
        if not genome._genes[index].enabled:
            return False
        var node = -1
        for i in range(len(self._split_edges)):
            if self._split_edges[i] == innovation:
                node = self._split_nodes[i]
        if node >= 0:
            for existing in genome._nodes:
                if existing == node:
                    return False
        else:
            if self._next_node == Int.max:
                raise Error("node ID exhaustion")
            node = self._next_node
            self._next_node += 1
            self._split_edges.append(innovation)
            self._split_nodes.append(node)
        var gene = genome._genes[index].copy()
        var incoming = self._innovation(gene.source, node)
        var outgoing = self._innovation(node, gene.target)
        genome._genes[index].enabled = False
        genome._nodes.append(node)
        _insert_gene(
            genome, NEATConnection(incoming, gene.source, node, 1, True)
        )
        _insert_gene(
            genome,
            NEATConnection(outgoing, node, gene.target, gene.weight, True),
        )
        return True


def _compatible(a: NEATGenome, b: NEATGenome) raises:
    if a._inputs != b._inputs or a._outputs != b._outputs:
        raise Error("network dimensions differ")
    var j = 0
    for gene in a._genes:
        while j < len(b._genes) and b._genes[j].innovation < gene.innovation:
            j += 1
        if j < len(b._genes) and b._genes[j].innovation == gene.innovation:
            if (
                gene.source != b._genes[j].source
                or gene.target != b._genes[j].target
            ):
                raise Error("incompatible innovation history")


def neat_crossover(
    a: NEATGenome, b: NEATGenome, *, seed: UInt64, equal_fitness: Bool = False
) raises -> NEATGenome:
    """Owned child: a is fitter unless equal_fitness; parents unchanged.

    Matching genes choose either parent uniformly; disabled in either parent
    means 75% chance of disabled child. Unmatched genes come from a, or both
    on equal fitness. Recurrent union is valid. Require shared history/schema.
    O(Va+Vb*(Va+Vb)+Ea+Eb) time, O(Va+Vb+Ea+Eb) storage.
    """
    _compatible(a, b)
    var child = a.copy()
    child._genes = List[NEATConnection]()
    if equal_fitness:
        for node in b._nodes:
            var present = False
            for existing in child._nodes:
                present = present or existing == node
            if not present:
                child._nodes.append(node)
    var rng = _OptimizationRandom(seed)
    var i = 0
    var j = 0
    while i < len(a._genes) or j < len(b._genes):
        if j == len(b._genes) or (
            i < len(a._genes)
            and a._genes[i].innovation < b._genes[j].innovation
        ):
            child._genes.append(a._genes[i].copy())
            i += 1
        elif (
            i == len(a._genes)
            or b._genes[j].innovation < a._genes[i].innovation
        ):
            if equal_fitness:
                child._genes.append(b._genes[j].copy())
            j += 1
        else:
            var gene = a._genes[i].copy()
            if rng.unit() < 0.5:
                gene = b._genes[j].copy()
            if not a._genes[i].enabled or not b._genes[j].enabled:
                gene.enabled = rng.unit() >= 0.75
            child._genes.append(gene^)
            i += 1
            j += 1
    return child^


def neat_distance(
    a: NEATGenome,
    b: NEATGenome,
    *,
    excess: Float64 = 1,
    disjoint: Float64 = 1,
    weight: Float64 = 0.4,
) raises -> Float64:
    """NEAT compatibility: cE*E/N+cD*D/N+cW*mean matching weight difference.

    N=max gene count, or 1 for fewer than 20 genes; no matches contribute zero
    weight difference. Disabled genes included. Require shared history/schema
    and finite nonnegative coefficients. Overflow raises. Empty pair is zero.
    O(Ea+Eb) time, O(1) auxiliary storage; no mutation.
    """
    _compatible(a, b)
    if (
        not isfinite(excess)
        or not isfinite(disjoint)
        or not isfinite(weight)
        or min(excess, min(disjoint, weight)) < 0
    ):
        raise Error("invalid distance coefficient")
    var i = 0
    var j = 0
    var d = 0
    var matches = 0
    var difference: Float64 = 0
    while i < len(a._genes) and j < len(b._genes):
        if a._genes[i].innovation == b._genes[j].innovation:
            difference += abs(a._genes[i].weight - b._genes[j].weight)
            matches += 1
            i += 1
            j += 1
        elif a._genes[i].innovation < b._genes[j].innovation:
            d += 1
            i += 1
        else:
            d += 1
            j += 1
    var e = len(a._genes) - i + len(b._genes) - j
    var n = max(len(a._genes), len(b._genes))
    if n < 20:
        n = 1
    var result = excess * (Float64(e) / Float64(n)) + disjoint * (
        Float64(d) / Float64(n)
    )
    if matches > 0:
        result += weight * (difference / Float64(matches))
    if not isfinite(result):
        raise Error("distance overflow")
    return result


def neat_species(
    population: List[NEATGenome], threshold: Float64
) raises -> List[Int]:
    """Return contiguous species IDs using first-compatible fixed representatives.

    First member defines each representative; distance < threshold joins it.
    Require finite threshold>=0 and shared history/schema. Order dependent;
    zero threshold yields singleton species. Empty input returns empty list.
    No mutation; O(P²*(Emax+1)) time, O(P) auxiliary/output space.
    """
    if not isfinite(threshold) or threshold < 0:
        raise Error("invalid species threshold")
    var representatives = List[Int]()
    var labels = List[Int]()
    for i in range(len(population)):
        var label = len(representatives)
        for j in range(len(representatives)):
            if (
                neat_distance(population[i], population[representatives[j]])
                < threshold
            ):
                label = j
                break
        if label == len(representatives):
            representatives.append(i)
        labels.append(label)
    return labels^
