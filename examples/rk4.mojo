from datastructures import ExplicitStepper


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -y[0]


def main() raises:
    var initial: List[Float64] = [1]
    var solver = ExplicitStepper(0, initial)
    _ = solver.rk4(decay, 0.125)
    print(solver.time(), solver.state()[0])
