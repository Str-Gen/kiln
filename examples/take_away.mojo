"""Choose a move in a take-away game: take 1 or 2; last mover wins."""
from datastructures import MCTSProblem, monte_carlo_tree_search
from std.math import min


@fieldwise_init
struct Position(Copyable, Movable):
    var stones: Int
    var root_turn: Bool


struct TakeAway(MCTSProblem):
    comptime State = Position
    comptime Action = Int

    def __init__(out self):
        pass

    def action_count(mut self, state: Position) -> Int:
        return min(2, state.stones)

    def action_at(mut self, state: Position, index: Int) -> Int:
        return index + 1

    def apply(mut self, mut state: Position, action: Int):
        state.stones -= action
        state.root_turn = not state.root_turn

    def maximizing(mut self, state: Position) -> Bool:
        return state.root_turn

    def evaluate(mut self, state: Position) -> Float64:
        if state.stones == 0:
            return Float64(not state.root_turn)
        return 0.5


def main() raises:
    var game = TakeAway()
    var result = monte_carlo_tree_search(
        game,
        Position(8, True),
        seed=42,
        max_iterations=2000,
        max_nodes=256,
        max_depth=8,
    )
    print("Take:", result.action.value(), "(leave a multiple of three)")
    print("Iterations:", result.iterations, "nodes:", result.nodes)
    for stat in result.root_actions:
        print(
            "Take",
            stat.action_index + 1,
            "visits",
            stat.visits,
            "mean root reward",
            stat.mean_reward,
        )
