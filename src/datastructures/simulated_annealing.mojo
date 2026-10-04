"""Seeded scalar simulated annealing; see docs/simulated-annealing.md."""
from std.math import isfinite, log, max
from std.random import Random


trait AnnealingProblem:
    """Candidate, finite minimization score, and an in-place neighborhood.

    Candidate copies must be independent values. evaluate must depend only on
    the candidate and fixed problem data (counters are allowed). propose mutates
    a private candidate copy, preserving problem feasibility, and may use rng.
    Both callbacks may raise; their state changes are not rolled back. Empty
    candidates are permitted if both callbacks support them. Callback costs
    and storage are problem-specific; no candidate references may escape.
    """

    comptime Candidate: Copyable & Deinitable

    def evaluate(mut self, candidate: Self.Candidate) raises -> Float64:
        ...

    def propose(
        mut self, mut candidate: Self.Candidate, mut rng: Random[]
    ) raises:
        ...


@fieldwise_init
struct AnnealingResult[T: Copyable & Deinitable](Copyable, Movable):
    """Owned earliest best candidate, score, call/move counts and stop reason.

    evaluations includes the initial score; accepted_moves excludes it and
    includes ties. termination is evaluation_budget or target_reached. Fields
    are snapshots; caller edits need not preserve consistency. Copy/storage
    cost is that of T plus O(1) metadata; move cost follows T.
    """

    var candidate: Self.T
    var score: Float64
    var evaluations: Int
    var accepted_moves: Int
    var termination: String


def _annealing_accept(
    current: Float64, trial: Float64, temperature: Float64, unit: Float64
) -> Bool:
    # unit is in (0,1]; log avoids exponential underflow. Split only when
    # subtraction overflows: in that case the scores have opposite signs.
    if trial <= current:
        return True
    var delta = trial - current
    var scaled = delta / temperature
    if not isfinite(delta):
        scaled = trial / temperature - current / temperature
    return log(unit) < -scaled


def simulated_annealing[
    P: AnnealingProblem
](
    mut problem: P,
    initial: P.Candidate,
    *,
    seed: UInt64,
    max_evaluations: Int,
    initial_temperature: Float64 = 1.0,
    cooling_rate: Float64 = 0.99,
    minimum_temperature: Float64 = 1e-12,
    target_score: Optional[Float64] = None,
) raises -> AnnealingResult[P.Candidate]:
    """Minimize using one current state, a trial copy and a best snapshot.

    Require budget>=1, finite 0<minimum_temperature<=initial_temperature,
    finite 0<cooling_rate<=1, and a finite optional target. Validate before
    callbacks; reject nonfinite scores and propagate callback errors. Evaluate
    the initial copy once, then one proposal per remaining evaluation. Each
    proposal consumes one acceptance draw, even for improvements. Accept ties;
    retain the earliest best. After each proposal cool T=max(minimum,T*rate).
    Target checks include initialization and precede budget exhaustion.

    Borrow initial unchanged; mutate problem callback state. No views escape.
    With budget B, copy cost C and callback costs E/N, worst-case solver work
    is O(B*(1+C)+sum(E)+sum(N)), plus candidate destruction/moves. Storage is
    O(S) for constant-many candidates of size S, plus callback working memory.
    No optimum/convergence guarantee. See contract for RNG and FP repeatability.
    """
    if max_evaluations < 1:
        raise Error("evaluation budget must be positive")
    if (
        not isfinite(initial_temperature)
        or not isfinite(minimum_temperature)
        or minimum_temperature <= 0
        or initial_temperature < minimum_temperature
    ):
        raise Error("require finite 0 < minimum <= initial temperature")
    if not isfinite(cooling_rate) or cooling_rate <= 0 or cooling_rate > 1:
        raise Error("cooling rate must be finite and in (0, 1]")
    if target_score and not isfinite(target_score.value()):
        raise Error("target score must be finite")

    var rng = Random[](seed=seed)
    var current = initial.copy()
    var current_score = problem.evaluate(current)
    if not isfinite(current_score):
        raise Error("objective returned a non-finite score")
    var best = current.copy()
    var best_score = current_score
    var evaluations = 1
    var accepted = 0
    var temperature = initial_temperature
    while True:
        if target_score and best_score <= target_score.value():
            return AnnealingResult[P.Candidate](
                best^, best_score, evaluations, accepted, "target_reached"
            )
        if evaluations == max_evaluations:
            return AnnealingResult[P.Candidate](
                best^, best_score, evaluations, accepted, "evaluation_budget"
            )
        var trial = current.copy()
        problem.propose(trial, rng)
        var trial_score = problem.evaluate(trial)
        evaluations += 1
        if not isfinite(trial_score):
            raise Error("objective returned a non-finite score")
        var words = rng.step()
        var bits = (UInt64(words[0]) << 32) | UInt64(words[1])
        var unit = Float64((bits >> 11) + 1) * (1.0 / 9007199254740992.0)
        if _annealing_accept(current_score, trial_score, temperature, unit):
            current = trial^
            current_score = trial_score
            accepted += 1
            if current_score < best_score:
                best = current.copy()
                best_score = current_score
        temperature = max(minimum_temperature, temperature * cooling_rate)
