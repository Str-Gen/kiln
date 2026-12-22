"""Inspect a trial before accepting a time step."""

from datastructures import (
    VelocityVerlet,
    DenseStep,
    StepStatus,
    Dopri5,
)


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -y[0]


def main() raises:
    var y: List[Float64] = [1]
    var solver = Dopri5(0, y)
    var calls = solver.trial(decay, 0.125)
    print(
        calls,
        solver.trial_time(),
        solver.trial_state()[0],
        solver.estimate()[0],
    )
    solver.accept()
    print(solver.time(), solver.state()[0])

    var controlled = solver.controlled_step(
        decay,
        2,
        absolute_tolerance=1e-10,
        relative_tolerance=1e-10,
        reuse_derivative=True,
    )
    if controlled.status == StepStatus.accepted:
        print(solver.time(), solver.state()[0], controlled.attempts)
        var segment = DenseStep(solver)
        var middle = (segment.start_time() + segment.end_time()) * 0.5
        print(middle, segment.component(middle, 0))
    else:
        print(controlled.status, controlled.next_step)

    var speed: List[Float64] = [0]
    var orbit = VelocityVerlet(0, y, speed, 1.0 / 64)
    for _ in range(64):
        _ = orbit.advance(decay, reuse_acceleration=True)
    print(orbit.time(), orbit.position()[0], orbit.velocity()[0])
