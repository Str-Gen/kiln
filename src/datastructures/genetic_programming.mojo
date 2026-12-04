"""Scalar arithmetic expression-tree GP; see docs/genetic-programming.md."""

from std.collections import ImmSpan, Span
from std.math import isfinite
from std.sys import size_of
from .differential_evolution import _DERandom


struct GPNode(ImplicitlyCopyable, Movable):
    """Prefix token: CONSTANT=0, VARIABLE=1, ADD=2, SUBTRACT=3, MULTIPLY=4,
    DIVIDE=5. Binary functions consume two subtrees, left first.
    Fields are validated when constructing a tree; unused fields are ignored.
    Construction/copy/storage O(1); tokens own their values.
    """

    comptime CONSTANT = 0
    comptime VARIABLE = 1
    comptime ADD = 2
    comptime SUBTRACT = 3
    comptime MULTIPLY = 4
    comptime DIVIDE = 5

    var operation: Int
    var value: Float64
    var variable: Int

    def __init__(
        out self, operation: Int, value: Float64 = 0, variable: Int = 0
    ):
        self.operation = operation
        self.value = value
        self.variable = variable


struct ExpressionTree(Copyable, Movable):
    """Validated nonempty prefix tree with owned storage and no shared nodes.

    Constants are finite, variable indices nonnegative. Operations never mutate
    trees; copies and returned token lists are independent. Storage/copy O(n),
    move O(1). Node indices refer to this snapshot only. See the contract.
    """

    var _nodes: List[GPNode]
    var _depth: Int

    def __init__(out self, nodes: List[GPNode]) raises:
        """Copy and validate a token list; malformed or empty input raises."""
        self = Self(Span(nodes))

    def __init__(out self, nodes: ImmSpan[GPNode, _]) raises:
        """Copy/validate prefix tokens in O(n) time/space; malformed/empty raises.
        Depth counts edges (a terminal has depth zero). No recursive calls.
        """
        var depths = List[Int]()
        for i in range(len(nodes) - 1, -1, -1):
            var node = nodes[i]
            if node.operation < 0 or node.operation > 5:
                raise Error("unknown GP operation")
            if node.operation == GPNode.CONSTANT and not isfinite(node.value):
                raise Error("constant must be finite")
            if node.operation == GPNode.VARIABLE and node.variable < 0:
                raise Error("variable index must be nonnegative")
            var depth = 0
            if node.operation >= GPNode.ADD:
                if len(depths) < 2:
                    raise Error("missing expression operands")
                var left = depths.pop()
                var right = depths.pop()
                depth = 1 + max(left, right)
            depths.append(depth)
        if len(depths) != 1:
            raise Error("require exactly one nonempty expression")
        self._depth = depths[0]
        self._nodes = List[GPNode](capacity=len(nodes))
        self._nodes.extend(nodes)

    def size(self) -> Int:
        """Return node count in O(1)."""
        return len(self._nodes)

    def depth(self) -> Int:
        """Return maximum edge depth in O(1)."""
        return self._depth

    def nodes(self) -> List[GPNode]:
        """Return an independent prefix snapshot in O(n) time/space."""
        return self._nodes.copy()

    def nodes_view(self) -> ImmSpan[GPNode, origin_of(self._nodes[0])]:
        """Borrow all prefix tokens in O(1); the view borrows the tree."""
        return self._nodes[:]

    def _end(self, index: Int) raises -> Int:
        if index < 0 or index >= self.size():
            raise Error("subtree index out of range")
        var pending = 1
        var end = index
        while pending > 0:
            pending -= 1
            if self._nodes[end].operation >= GPNode.ADD:
                pending += 2
            end += 1
        return end

    def subtree(self, index: Int) raises -> Self:
        """Copy subtree at prefix index; invalid index raises. O(k) time/space.
        """
        var end = self._end(index)
        return Self(self.nodes_view()[index:end])

    def replace_subtree(self, index: Int, replacement: Self) raises -> Self:
        """Return independent tree replacing indexed subtree; bad index raises.
        O(n+m) time/space for n source and m replacement nodes; inputs unchanged.
        No size/depth restriction here: the solver enforces its own limits.
        """
        var end = self._end(index)
        var tokens = List[GPNode]()
        for i in range(index):
            tokens.append(self._nodes[i])
        for token in replacement._nodes:
            tokens.append(token)
        for i in range(end, self.size()):
            tokens.append(self._nodes[i])
        return Self(tokens)

    def evaluate(self, inputs: List[Float64]) raises -> Float64:
        """Evaluate against a borrowed list of input values."""
        return self.evaluate(Span(inputs))

    def evaluate(self, inputs: ImmSpan[Float64, _]) raises -> Float64:
        """Evaluate in O(n) time/space, borrowing inputs; never mutates either.
        Empty inputs work for constant-only trees. Missing/nonfinite referenced
        inputs raise (unused inputs ignored). Division by abs(rhs)<=1e-12 gives
        1; any nonfinite arithmetic result gives 0, keeping execution finite.
        """
        var stack = List[Float64]()
        for i in range(self.size() - 1, -1, -1):
            var token = self._nodes[i]
            var value = token.value
            if token.operation == GPNode.VARIABLE:
                if token.variable >= len(inputs):
                    raise Error("missing expression input")
                value = inputs[token.variable]
                if not isfinite(value):
                    raise Error("expression input must be finite")
            elif token.operation >= GPNode.ADD:
                var left = stack.pop()
                var right = stack.pop()
                if token.operation == GPNode.ADD:
                    value = left + right
                elif token.operation == GPNode.SUBTRACT:
                    value = left - right
                elif token.operation == GPNode.MULTIPLY:
                    value = left * right
                else:
                    value = 1
                    if abs(right) > 1e-12:
                        value = left / right
                if not isfinite(value):
                    value = 0
            stack.append(value)
        return stack[0]


trait GPObjective:
    """Minimize finite fitness; evaluate may mutate counters or raise.
    Scores must depend only on the tree and fixed data for elite caching.
    No tree borrow escapes. Users may add size penalties or rule objectives.
    """

    def evaluate(mut self, candidate: ExpressionTree) raises -> Float64:
        ...


@fieldwise_init
struct GPResult(Copyable, Movable):
    """Owned first best tree/score, call count, complete offspring generations,
    and termination (target_reached/evaluation_budget). Fields are snapshots.
    Storage/copy O(n), move O(1); no aliases to objective data or population.
    """

    var candidate: ExpressionTree
    var score: Float64
    var evaluations: Int
    var generations: Int
    var termination: String


def _gp_grow(
    mut rng: _DERandom, variables: Int, max_nodes: Int, max_depth: Int
) raises -> ExpressionTree:
    var tokens = List[GPNode]()
    var pending: List[Int] = [0]
    while len(pending) > 0:
        var depth = pending.pop()
        # Reserve one terminal for every pending slot before adding children.
        if (
            depth < max_depth
            and max_nodes - len(tokens) - len(pending) >= 3
            and rng.unit() < 0.5
        ):
            tokens.append(GPNode(2 + rng.below(4)))
            pending.append(depth + 1)
            pending.append(depth + 1)
        elif variables > 0 and rng.unit() < 0.5:
            tokens.append(
                GPNode(GPNode.VARIABLE, variable=rng.below(variables))
            )
        else:
            tokens.append(GPNode(GPNode.CONSTANT, 2 * rng.unit() - 1))
    return ExpressionTree(tokens)


def _gp_tournament(mut rng: _DERandom, scores: List[Float64], size: Int) -> Int:
    var winner = rng.below(len(scores))
    for _ in range(1, size):
        var challenger = rng.below(len(scores))
        if scores[challenger] < scores[winner]:
            winner = challenger
    return winner


def genetic_programming[
    Objective: GPObjective
](
    mut objective: Objective,
    variable_count: Int,
    *,
    seed: UInt64,
    max_evaluations: Int,
    population_size: Int = 40,
    max_nodes: Int = 127,
    max_depth: Int = 8,
    tournament_size: Int = 3,
    crossover_probability: Float64 = 0.8,
    mutation_probability: Float64 = 0.2,
    target_score: Optional[Float64] = None,
) raises -> GPResult:
    """Evolve arithmetic trees with tournaments, subtree variation and one elite.

    Require variables>=0, P>=2, budget>=P, nodes>=1, depth>=0, tournament>=1,
    finite probabilities in [0,1] and finite optional target. Bad configuration
    raises before calls; nonfinite fitness raises and objective errors propagate.
    Zero variables evolves constants. Exact budget unless target/error; target
    tested after every call, including initialization. Equal scores retain first
    best. Oversize/deep variation falls back to its unchanged parent (no retry).
    Only objective state mutates; no global RNG. Expected O(B*(N+T)+fitness costs)
    time, O(P*N) memory. No convergence guarantee. See contract for draw order.
    """
    if (
        variable_count < 0
        or population_size < 2
        or max_evaluations < population_size
    ):
        raise Error(
            "require variables >= 0, population >= 2 and budget >= population"
        )
    if max_nodes < 1 or max_depth < 0 or tournament_size < 1:
        raise Error("invalid tree or tournament limits")
    if (
        not isfinite(crossover_probability)
        or crossover_probability < 0
        or crossover_probability > 1
        or not isfinite(mutation_probability)
        or mutation_probability < 0
        or mutation_probability > 1
    ):
        raise Error("probabilities must be finite and in [0,1]")
    if target_score and not isfinite(target_score.value()):
        raise Error("target must be finite")
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    if (
        max_nodes > MAX_INT // size_of[GPNode]() // 2
        or population_size > MAX_INT // size_of[ExpressionTree]()
        or max_nodes > MAX_INT // size_of[GPNode]() // population_size
    ):
        raise Error("tree/population storage size overflows Int")
    var rng = _DERandom(seed)
    var population = List[ExpressionTree]()
    var scores = List[Float64]()
    var zero: List[GPNode] = [GPNode(GPNode.CONSTANT)]
    var best = ExpressionTree(zero)
    var best_score = Float64(0)
    var evaluations = 0
    var generations = 0
    while evaluations < max_evaluations:
        var initializing = evaluations == 0
        var next_population = List[ExpressionTree]()
        var next_scores = List[Float64]()
        if not initializing:
            next_population.append(best.copy())
            next_scores.append(best_score)
        while len(next_population) < population_size:
            var candidate: ExpressionTree
            if initializing:
                candidate = _gp_grow(rng, variable_count, max_nodes, max_depth)
            else:
                var parent = _gp_tournament(rng, scores, tournament_size)
                candidate = population[parent].copy()
                if rng.unit() < crossover_probability:
                    var donor = _gp_tournament(rng, scores, tournament_size)
                    var cut = rng.below(candidate.size())
                    var branch = population[donor].subtree(
                        rng.below(population[donor].size())
                    )
                    var crossed = candidate.replace_subtree(cut, branch)
                    if (
                        crossed.size() <= max_nodes
                        and crossed.depth() <= max_depth
                    ):
                        candidate = crossed^
                if rng.unit() < mutation_probability:
                    var cut = rng.below(candidate.size())
                    var branch = _gp_grow(
                        rng, variable_count, max_nodes, max_depth
                    )
                    var mutated = candidate.replace_subtree(cut, branch)
                    if (
                        mutated.size() <= max_nodes
                        and mutated.depth() <= max_depth
                    ):
                        candidate = mutated^
            var score = objective.evaluate(candidate)
            evaluations += 1
            if not isfinite(score):
                raise Error("objective returned nonfinite fitness")
            if evaluations == 1 or score < best_score:
                best = candidate.copy()
                best_score = score
            next_population.append(candidate^)
            next_scores.append(score)
            var completed = generations + Int(
                not initializing and len(next_population) == population_size
            )
            var reached = False
            if target_score:
                reached = best_score <= target_score.value()
            if reached or evaluations == max_evaluations:
                var termination = String("evaluation_budget")
                if reached:
                    termination = "target_reached"
                return GPResult(
                    best^, best_score, evaluations, completed, termination^
                )
        population = next_population^
        scores = next_scores^
        if not initializing:
            generations += 1
    raise Error("unreachable evaluation budget")
