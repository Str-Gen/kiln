"""Inspect a forced decay trial and choose when to commit it."""

from datastructures import StiffStepper


def system(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -40 * y[0] + t


def derivatives(
    t: Float64, y: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    j[0] = -40
    ft[0] = 1


def main() raises:
    var initial: List[Float64] = [1]
    var solver = StiffStepper(0, initial)
    _ = solver.rosenbrock_trial(system, derivatives, 0.01)
    print(solver.time(), solver.trial_time(), solver.trial_state()[0])
    print("first stage", solver.stage(1)[0], "correction", solver.stage(6)[0])
    solver.accept()
    print(solver.time(), solver.state()[0])
