"""Translate an illustrative tail law to observation return levels."""
from datastructures import ParetoTail


def main() raises:
    var model = ParetoTail(12, 0.1, 0.2, 3)
    var periods: List[Float64] = [10, 20, 50, 100, 1000]
    var levels = model.return_levels[4](periods)
    for i in range(len(periods)):
        print(
            periods[i],
            "observations",
            levels[i],
            "tail probability",
            model.tail_probability(levels[i]),
        )
