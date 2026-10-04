from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.math import log, sqrt, min
from std.random import Random
from datastructures import MCTSProblem, monte_carlo_tree_search


@fieldwise_init
struct Bandit(MCTSProblem):
    comptime State = Int
    comptime Action = Int
    var scores: List[Float64]
    var trace: List[Int]
    var maximize: Bool

    def action_count(mut self, state: Int) -> Int:
        if state == -1:
            return len(self.scores)
        return 0

    def action_at(mut self, state: Int, index: Int) -> Int:
        return index

    def apply(mut self, mut state: Int, action: Int):
        state = action

    def maximizing(mut self, state: Int) -> Bool:
        return self.maximize

    def evaluate(mut self, state: Int) -> Float64:
        self.trace.append(state)
        if state == -1:
            return 0.5
        return self.scores[state]


def test_bandit_oracle() raises:
    # Independent flat UCB model compares every choice, count and mean.
    for maximize in [False, True]:
        for exploration in [Float64(0), Float64(1.4), Float64(10)]:
            var scores: List[Float64] = [0.25, 1.0, 0.0, 0.25]
            var problem = Bandit(scores.copy(), List[Int](), maximize)
            var result = monte_carlo_tree_search(
                problem,
                -1,
                seed=7,
                max_iterations=200,
                max_nodes=5,
                max_depth=1,
                exploration=exploration,
            )
            var counts: List[Int] = [0, 0, 0, 0]
            for step in range(200):
                var chosen = step
                if step >= 4:
                    chosen = 0
                    var best = Float64(-1)
                    for i in range(4):
                        var value = scores[i]
                        if not maximize:
                            value = 1.0 - value
                        value += exploration * sqrt(
                            log(Float64(step)) / Float64(counts[i])
                        )
                        if value > best:
                            chosen = i
                            best = value
                assert_equal(problem.trace[step], chosen)
                counts[chosen] += 1
            var best_index = 0
            for i in range(4):
                assert_equal(result.root_actions[i].action_index, i)
                assert_equal(result.root_actions[i].visits, counts[i])
                assert_equal(result.root_actions[i].mean_reward, scores[i])
                if counts[i] > counts[best_index]:
                    best_index = i
            assert_equal(result.action.value(), best_index)
            assert_equal(result.nodes, 5)
            assert_equal(result.iterations, 200)
            assert_true(not result.storage_exhausted)


def test_ties_and_boundaries() raises:
    var problem = Bandit([0.5, 0.5, 0.5], List[Int](), True)
    var empty = monte_carlo_tree_search(
        problem, -1, seed=0, max_iterations=0, max_nodes=1, max_depth=10
    )
    assert_true(not empty.action)
    assert_equal(empty.mean_reward, 0.0)
    assert_equal(len(problem.trace), 0)
    var tied = monte_carlo_tree_search(
        problem, -1, seed=0, max_iterations=6, max_nodes=4, max_depth=1
    )
    assert_equal(tied.action.value(), 0)
    for stat in tied.root_actions:
        assert_equal(stat.visits, 2)
    var cutoff = monte_carlo_tree_search(
        problem, -1, seed=0, max_iterations=3, max_nodes=10, max_depth=0
    )
    assert_true(not cutoff.action)
    assert_equal(cutoff.nodes, 1)
    assert_equal(cutoff.mean_reward, 0.5)
    var terminal = monte_carlo_tree_search(
        problem, 0, seed=0, max_iterations=3, max_nodes=10, max_depth=20
    )
    assert_true(not terminal.action)
    assert_equal(terminal.nodes, 1)
    var partial = monte_carlo_tree_search(
        problem, -1, seed=0, max_iterations=20, max_nodes=2, max_depth=1
    )
    assert_equal(partial.nodes, 2)
    assert_equal(len(partial.root_actions), 1)
    assert_equal(partial.root_actions[0].visits, 1)
    assert_true(partial.storage_exhausted)
    var no_edges = monte_carlo_tree_search(
        problem, -1, seed=0, max_iterations=20, max_nodes=1, max_depth=1
    )
    assert_true(not no_edges.action)
    assert_true(no_edges.storage_exhausted)


@fieldwise_init
struct Game(MCTSProblem):
    comptime State = List[Int]
    comptime Action = String
    var evaluations: Int
    var transitions: Int

    def action_count(mut self, state: List[Int]) -> Int:
        return min(2, state[0])

    def action_at(mut self, state: List[Int], index: Int) -> String:
        if index == 0:
            return "one"
        return "two"

    def apply(mut self, mut state: List[Int], action: String):
        self.transitions += 1
        if action == "one":
            state[0] -= 1
        else:
            state[0] -= 2
        state[1] = 1 - state[1]

    def maximizing(mut self, state: List[Int]) -> Bool:
        return state[1] == 1

    def evaluate(mut self, state: List[Int]) -> Float64:
        self.evaluations += 1
        if state[0] == 0:
            return Float64(1 - state[1])
        return 0.5


def minimax(stones: Int, root_turn: Bool) -> Float64:
    if stones == 0:
        return Float64(not root_turn)
    var best = Float64(0 if root_turn else 1)
    for take in range(1, min(2, stones) + 1):
        var value = minimax(stones - take, not root_turn)
        if (root_turn and value > best) or (not root_turn and value < best):
            best = value
    return best


def test_minimax_and_ownership() raises:
    for stones in [1, 2, 4, 5, 7, 8]:
        for turn in [0, 1]:
            var problem = Game(0, 0)
            var initial: List[Int] = [stones, turn]
            var result = monte_carlo_tree_search(
                problem,
                initial,
                seed=91,
                max_iterations=1500,
                max_nodes=256,
                max_depth=8,
            )
            var take = 1 if result.action.value() == "one" else 2
            assert_equal(
                minimax(stones - take, turn == 0), minimax(stones, turn == 1)
            )
            assert_equal(initial[0], stones)
            assert_equal(initial[1], turn)
            assert_equal(problem.evaluations, 1500)
            assert_true(problem.transitions <= 1500 * 8)
            var total = 0
            for stat in result.root_actions:
                total += stat.visits
            assert_equal(total, 1500)
            var snapshot = result.copy()
            result.root_actions[0].visits = -1
            assert_true(snapshot.root_actions[0].visits > 0)


@fieldwise_init
struct Cycle(MCTSProblem):
    comptime State = Int
    comptime Action = Int
    var trace: List[Int]

    def action_count(mut self, state: Int) -> Int:
        return 3

    def action_at(mut self, state: Int, index: Int) -> Int:
        return index

    def apply(mut self, mut state: Int, action: Int):
        self.trace.append(action)
        state = (state + action) % 3

    def maximizing(mut self, state: Int) -> Bool:
        return True

    def evaluate(mut self, state: Int) -> Float64:
        return Float64(state) / 2.0


def test_seeded_rollout_and_cycle() raises:
    for seed in [UInt64(0), UInt64(17), UInt64.MAX]:
        var problem = Cycle(List[Int]())
        var result = monte_carlo_tree_search(
            problem, 0, seed=seed, max_iterations=13, max_nodes=1, max_depth=7
        )
        assert_equal(len(problem.trace), 91)
        assert_equal(result.nodes, 1)
        # Independent stdlib draw protocol, including rejection.
        var rng = Random[](seed=seed)
        for i in range(91):
            var words = rng.step()
            var bits = (UInt64(words[0]) << 32) | UInt64(words[1])
            while bits == 0:  # 2^64 mod 3 == 1
                words = rng.step()
                bits = (UInt64(words[0]) << 32) | UInt64(words[1])
            assert_equal(problem.trace[i], Int(bits % 3))
        var again = Cycle(List[Int]())
        var repeated = monte_carlo_tree_search(
            again, 0, seed=seed, max_iterations=13, max_nodes=1, max_depth=7
        )
        assert_equal(repeated.mean_reward, result.mean_reward)
        for i in range(91):
            assert_equal(problem.trace[i], again.trace[i])


def test_validation() raises:
    var problem = Bandit([0.5], List[Int](), True)
    for mode in range(7):
        with assert_raises():
            _ = monte_carlo_tree_search(
                problem,
                -1,
                seed=0,
                max_iterations=-1 if mode == 0 else 1,
                max_nodes=0 if mode == 1 else 2,
                max_depth=-1 if mode == 2 else 1,
                exploration=Float64(-1) if mode
                == 3 else (
                    Float64("nan") if mode
                    == 4 else (Float64("inf") if mode == 5 else Float64(1e7))
                ),
            )
    assert_equal(len(problem.trace), 0)
    for score in [Float64(-0.1), Float64(1.1), Float64("nan"), Float64("inf")]:
        var bad = Bandit([score], List[Int](), True)
        with assert_raises():
            _ = monte_carlo_tree_search(
                bad, -1, seed=0, max_iterations=1, max_nodes=2, max_depth=1
            )


@fieldwise_init
struct Failing(MCTSProblem):
    comptime State = Int
    comptime Action = Int
    var mode: Int

    def action_count(mut self, state: Int) raises -> Int:
        if self.mode == 0:
            raise Error("count failure")
        if self.mode == 1:
            return -1
        return 1

    def action_at(mut self, state: Int, index: Int) raises -> Int:
        if self.mode == 2:
            raise Error("action failure")
        return 0

    def apply(mut self, mut state: Int, action: Int) raises:
        if self.mode == 3:
            raise Error("transition failure")
        state += 1

    def maximizing(mut self, state: Int) raises -> Bool:
        if self.mode == 4:
            raise Error("perspective failure")
        return True

    def evaluate(mut self, state: Int) raises -> Float64:
        if self.mode == 5:
            raise Error("evaluation failure")
        return 0.5


def test_callback_errors() raises:
    for mode in range(6):
        var problem = Failing(mode)
        with assert_raises():
            _ = monte_carlo_tree_search(
                problem, 0, seed=0, max_iterations=3, max_nodes=3, max_depth=2
            )


def test_capped_tree_repeatability() raises:
    for cap in [1, 2, 3, 4, 7, 20]:
        for budget in [0, 1, 2, 10, 50]:
            var initial: List[Int] = [8, 1]
            var first = Game(0, 0)
            var second = Game(0, 0)
            var a = monte_carlo_tree_search(
                first,
                initial,
                seed=7,
                max_iterations=budget,
                max_nodes=cap,
                max_depth=4,
            )
            var b = monte_carlo_tree_search(
                second,
                initial,
                seed=7,
                max_iterations=budget,
                max_nodes=cap,
                max_depth=4,
            )
            assert_true(a.nodes <= cap)
            assert_true(a.nodes <= budget + 1)
            assert_equal(first.evaluations, budget)
            assert_true(first.transitions <= budget * 4)
            assert_equal(a.mean_reward, b.mean_reward)
            assert_equal(a.nodes, b.nodes)
            assert_equal(a.storage_exhausted, b.storage_exhausted)
            assert_equal(len(a.root_actions), len(b.root_actions))
            for i in range(len(a.root_actions)):
                assert_equal(a.root_actions[i].visits, b.root_actions[i].visits)
                assert_equal(
                    a.root_actions[i].mean_reward, b.root_actions[i].mean_reward
                )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
