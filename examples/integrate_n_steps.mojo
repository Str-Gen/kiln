from datastructures import ExplicitStepper, ExplicitMethod, integrate_n_steps


def growth(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = y[0]


def observe(t: Float64, y: List[Float64]) raises:
    print(t, y[0])


def main() raises:
    var initial: List[Float64] = [1]
    var solver = ExplicitStepper(0, initial)
    _ = integrate_n_steps(
        solver, growth, observe, 0.25, 4, method=ExplicitMethod.cash_karp
    )
