from datastructures import Nesterov, DifferentiableObjective


@fieldwise_init
struct Bowl(DifferentiableObjective):
    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        var g: List[Float64] = [2 * x[0], 2 * x[1]]
        return x[0] * x[0] + x[1] * x[1], g^


def main() raises:
    var x: List[Float64] = [1, -2]
    var state = Nesterov[2](x, 0.1, 0.6)
    var bowl = Bowl()
    for _ in range(10):
        print(state.advance(bowl))
