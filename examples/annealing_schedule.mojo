"""Minimize total completion time by swapping jobs on one machine."""
from std.random import Random
from std.testing import assert_equal
from datastructures import AnnealingProblem, simulated_annealing


@fieldwise_init
struct Schedule(AnnealingProblem):
    comptime Candidate = List[Int]
    var durations: List[Int]

    def evaluate(mut self, candidate: List[Int]) raises -> Float64:
        var elapsed = 0
        var total = 0
        for job in candidate:
            elapsed += self.durations[job]
            total += elapsed
        return Float64(total)

    def propose(mut self, mut candidate: List[Int], mut rng: Random[]) raises:
        if len(candidate) < 2:
            return
        var words = rng.step()
        # Modulo sampling suffices for this heuristic example; it is biased
        # when the job count does not divide 2^32. Self-swaps are allowed.
        var i = Int(UInt64(words[0]) % UInt64(len(candidate)))
        var j = Int(UInt64(words[1]) % UInt64(len(candidate)))
        var saved = candidate[i]
        candidate[i] = candidate[j]
        candidate[j] = saved


def main() raises:
    var problem = Schedule([8, 3, 5, 1, 2])
    var initial: List[Int] = [0, 1, 2, 3, 4]
    var result = simulated_annealing(
        problem,
        initial,
        seed=42,
        max_evaluations=2000,
        initial_temperature=20.0,
        cooling_rate=0.995,
    )
    print("Initial total completion time:", problem.evaluate(initial))
    print("Best total completion time:", result.score)
    print("Job order:", result.candidate)
    print("Evaluations:", result.evaluations)
    # For these unconstrained jobs, shortest processing time first is optimal.
    assert_equal(result.score, 40.0)
