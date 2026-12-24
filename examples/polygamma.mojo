"""Third derivative of digamma and the fourth reciprocal-power sum."""
from datastructures import polygamma, polygamma_many


def main() raises:
    print(polygamma[3](1) / 6)
    var x: List[Float64] = [-2.5, -1.75, 0.5, 1, 2, 16, 128]
    print(polygamma_many[3, 4](x))
