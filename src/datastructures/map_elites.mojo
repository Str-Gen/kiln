"""Scalar grid MAP-Elites for generic owning genomes; see docs/map-elites.md."""

from std.collections import ImmSpan, Span
from std.math import isfinite
from ._optimization_random import _OptimizationRandom


@fieldwise_init
struct MAPElitesEvaluation(Copyable, Movable):
    """Owned finite fitness and descriptor; copy/storage O(D), move O(1)."""

    var fitness: Float64
    var descriptor: List[Float64]


trait MAPElitesProblem:
    """Domain evaluation and one-parent variation, with caller-owned state.

    evaluate returns finite fitness and D finite features. mutate borrows an
    unchanged parent and returns an owned child using its supplied random seed.
    Both may raise or update policy state (including a shared NEAT tracker).
    Callback costs are additional to solver costs. No global RNG is used.
    """

    comptime Genome: Copyable & Deinitable

    def evaluate(
        mut self, candidate: Self.Genome
    ) raises -> MAPElitesEvaluation:
        ...

    def mutate(
        mut self, parent: Self.Genome, seed: UInt64
    ) raises -> Self.Genome:
        ...


struct MAPElitesGrid(Copyable, Movable):
    """Immutable grid configuration with last-axis-fastest cell IDs.

    Private fields must not be edited. Copy/storage O(D), move O(1).
    """

    var _lower: List[Float64]
    var _upper: List[Float64]
    var _bins: List[Int]
    var _cells: Int

    def __init__(
        out self, lower: List[Float64], upper: List[Float64], bins: List[Int]
    ) raises:
        """Copy D>0 bounds/counts in O(D). Invalid configuration raises.

        Require equal lengths, finite lower<upper and finite positive widths,
        bins in [1,2^53], and product fitting Int. Does not allocate cell storage.
        """
        if (
            len(lower) == 0
            or len(upper) != len(lower)
            or len(bins) != len(lower)
        ):
            raise Error("grid dimensions must match and be nonempty")
        var cells = 1
        for i in range(len(lower)):
            var width = upper[i] - lower[i]
            if (
                not isfinite(lower[i])
                or not isfinite(upper[i])
                or not isfinite(width)
                or width <= 0
                or bins[i] < 1
                or bins[i] > 9007199254740992
            ):
                raise Error("invalid grid bounds or bin count")
            if cells > Int.max // bins[i]:
                raise Error("grid cell count overflow")
            cells *= bins[i]
        self._lower = lower.copy()
        self._upper = upper.copy()
        self._bins = bins.copy()
        self._cells = cells

    def dimensions(self) -> Int:
        """Number of feature axes; O(1), no mutation."""
        return len(self._bins)

    def cell_count(self) -> Int:
        """Total number of possible cells (positive); O(1), no mutation."""
        return self._cells

    def cell_index(self, descriptor: List[Float64]) raises -> Int:
        """Map a borrowed list of feature values to a grid cell."""
        return self.cell_index(Span(descriptor))

    def cell_index(self, descriptor: ImmSpan[Float64, _]) raises -> Int:
        """Map D finite features in O(D); return -1 outside closed grid bounds.

        Wrong dimension/nonfinite features raise, including outside points.
        Interior bins are left-closed/right-open; the upper endpoint belongs
        to the final bin. Floating arithmetic defines near-boundary rounding.
        No mutation or borrowed result.
        """
        if len(descriptor) != self.dimensions():
            raise Error("descriptor dimension mismatch")
        var outside = False
        for i in range(len(descriptor)):
            if not isfinite(descriptor[i]):
                raise Error("descriptor must be finite")
            outside = (
                outside
                or descriptor[i] < self._lower[i]
                or descriptor[i] > self._upper[i]
            )
        if outside:
            return -1
        var cell = 0
        for i in range(len(descriptor)):
            var fraction = (descriptor[i] - self._lower[i]) / (
                self._upper[i] - self._lower[i]
            )
            var bin_index = min(
                Int(fraction * Float64(self._bins[i])), self._bins[i] - 1
            )
            cell = cell * self._bins[i] + bin_index
        return cell


@fieldwise_init
struct MAPElite[Genome: Copyable & Deinitable](Copyable, Movable):
    """Owned snapshot: cell, genome, fitness and measured features.

    Copy/storage O(D + genome copy/storage), move O(1) for standard owning
    genomes. Editing snapshots never changes the source archive.
    """

    var cell: Int
    var genome: Self.Genome
    var fitness: Float64
    var descriptor: List[Float64]


struct MAPElitesArchive[Genome: Copyable & Deinitable](Copyable, Movable):
    """One elite per cell, dense index plus compact occupied entries.

    Private fields must not be edited. Elite access supports owned snapshots
    and read-only borrows. Memory O(C + D + K*D + stored genomes). See full contract
    for copy/destruction and allocation costs. No deletion or rebinning.
    """

    var _grid: MAPElitesGrid
    var _maximize: Bool
    var _slots: List[Int]
    var _elites: List[MAPElite[Self.Genome]]

    def __init__(out self, grid: MAPElitesGrid, *, maximize: Bool = True):
        """Create empty archive in O(C+D) time/storage; copy grid configuration.

        Larger fitness wins by default; maximize=False minimizes. Dense cell
        allocation must fit available memory. Genome needs no default value.
        """
        self._grid = grid.copy()
        self._maximize = maximize
        self._slots = List[Int](length=grid.cell_count(), fill=-1)
        self._elites = List[MAPElite[Self.Genome]]()

    def size(self) -> Int:
        """Occupied cell count; initially zero, O(1)."""
        return len(self._elites)

    def coverage(self) -> Float64:
        """Occupied/total cells in [0,1]; empty archive returns zero, O(1)."""
        return Float64(self.size()) / Float64(self._grid.cell_count())

    def contains(self, cell: Int) raises -> Bool:
        """Test occupancy in O(1); out-of-range IDs raise, empty cells are false.
        """
        if cell < 0 or cell >= len(self._slots):
            raise Error("cell ID out of range")
        return self._slots[cell] >= 0

    def elite(self, cell: Int) raises -> MAPElite[Self.Genome]:
        """Owned snapshot, O(D+genome copy); missing/invalid cell raises."""
        return self.elite_ref(cell).copy()

    def elite_ref(
        self, cell: Int
    ) raises -> ref[self._elites[0]] MAPElite[Self.Genome]:
        """Borrow a cell's elite read-only in O(1); missing/invalid cell raises.

        The reference borrows the archive and must finish before mutation,
        replacement, or destruction of the archive.
        """
        if not self.contains(cell):
            raise Error("cell is empty")
        return self._elites[self._slots[cell]]

    def occupied_cells(self) -> List[Int]:
        """Owned cell IDs in first-insertion order; empty list if empty, O(K).
        """
        var cells = List[Int]()
        for elite in self._elites:
            cells.append(elite.cell)
        return cells^

    def sample(self, seed: UInt64) raises -> MAPElite[Self.Genome]:
        """Uniform occupied-cell snapshot; empty raises. Seed replays selection.

        Expected O(1) rejection-sampling draws plus O(D+genome copy). Random
        draws have no finite worst-case bound. Does not change archive state.
        """
        return self.sample_ref(seed).copy()

    def sample_ref(
        self, seed: UInt64
    ) raises -> ref[self._elites[0]] MAPElite[Self.Genome]:
        """Uniform read-only occupied-cell borrow; empty raises.

        Expected O(1) draws and no allocation. Uses the same selection as
        sample; the borrow has the same invalidation rules as elite_ref.
        """
        if self.size() == 0:
            raise Error("cannot sample an empty archive")
        var rng = _OptimizationRandom(seed)
        return self._elites[rng.below(self.size())]

    def insert(
        mut self, genome: Self.Genome, evaluation: MAPElitesEvaluation
    ) raises -> Bool:
        """Copy candidate only if empty cell or strictly better fitness; O(D+G).

        G is accepted genome copy/replaced destruction cost. Ties preserve the
        first elite. Finite outside descriptors return false. Invalid fitness
        or descriptors raise before mutation; rejected inputs remain unchanged.
        New-cell list growth adds O(K) worst-case, O(1) amortized moves.
        """
        if not isfinite(evaluation.fitness):
            raise Error("fitness must be finite")
        var cell = self._grid.cell_index(evaluation.descriptor)
        if cell < 0:
            return False
        var slot = self._slots[cell]
        if slot >= 0:
            var better = evaluation.fitness > self._elites[slot].fitness
            if not self._maximize:
                better = evaluation.fitness < self._elites[slot].fitness
            if not better:
                return False
        var elite = MAPElite[Self.Genome](
            cell,
            genome.copy(),
            evaluation.fitness,
            evaluation.descriptor.copy(),
        )
        if slot < 0:
            self._slots[cell] = self.size()
            self._elites.append(elite^)
        else:
            self._elites[slot] = elite^
        return True


@fieldwise_init
struct MAPElitesResult[Genome: Copyable & Deinitable](Copyable, Movable):
    """Owned archive plus evaluation and accepted-insertion counts.

    accepted includes first occupants and replacements, not ties/rejections.
    Copy/storage follow archive costs; no views into caller inputs.
    """

    var archive: MAPElitesArchive[Self.Genome]
    var evaluations: Int
    var accepted: Int


def map_elites[
    Problem: MAPElitesProblem
](
    mut problem: Problem,
    grid: MAPElitesGrid,
    initial_population: List[Problem.Genome],
    *,
    seed: UInt64,
    max_evaluations: Int,
    maximize: Bool = True,
) raises -> MAPElitesResult[Problem.Genome]:
    """Sequential MAP-Elites: evaluate seeds, uniformly mutate occupied elites.

    Require budget>=seed count and nonempty seeds for positive budget; validate
    before callbacks. Zero budget/empty seeds returns an empty archive. Seeds
    are evaluated once in input order. Every evaluated child (even outside the
    grid) consumes one evaluation. Empty archive after seeding raises only if
    further evaluations are requested. Callback errors propagate; policy state
    is not rolled back. Parents and initial inputs remain unchanged. See docs
    for bounds, reproducibility, and absence of convergence guarantees.
    """
    if max_evaluations < len(initial_population) or (
        max_evaluations > 0 and len(initial_population) == 0
    ):
        raise Error("budget must cover seeds; positive budget requires seeds")
    var archive = MAPElitesArchive[Problem.Genome](grid, maximize=maximize)
    var evaluations = 0
    var accepted = 0
    for genome in initial_population:
        var evaluation = problem.evaluate(genome)
        accepted += Int(archive.insert(genome, evaluation))
        evaluations += 1
    if evaluations < max_evaluations and archive.size() == 0:
        raise Error("no in-grid seed available for variation")
    var rng = _OptimizationRandom(seed)
    while evaluations < max_evaluations:
        ref parent = archive.sample_ref(rng.bits())
        var child = problem.mutate(parent.genome, rng.bits())
        var evaluation = problem.evaluate(child)
        accepted += Int(archive.insert(child, evaluation))
        evaluations += 1
    return MAPElitesResult[Problem.Genome](archive^, evaluations, accepted)
