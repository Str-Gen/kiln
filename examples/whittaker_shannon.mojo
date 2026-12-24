"""Reconstruct an isolated impulse on a finite sample grid."""
from datastructures import WhittakerShannon


def main() raises:
    var data: List[Float64] = [0.0, 0.0, 1.0, 0.0, 0.0]
    var pulse = WhittakerShannon(data, -2.0, 1.0)
    var times: List[Float64] = [-0.5, 0.0, 0.5, 1.0, 1.5]
    print(pulse.values[4](times))
    print(pulse.derivative(1.0))
