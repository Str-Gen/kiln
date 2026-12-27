from datastructures import SeparableStepper


def drift(p: List[Float64], mut dq: List[Float64]):
    dq[0] = p[0] / 2


def kick(q: List[Float64], mut dp: List[Float64]):
    dp[0] = -q[0]


def main() raises:
    var position: List[Float64] = [1]
    var momentum: List[Float64] = [2]
    var orbit = SeparableStepper(0, position, momentum)
    _ = orbit.symplectic_euler(drift, kick, 0.5)
    print(orbit.position()[0], orbit.momentum()[0])  # 1.5 1.25
