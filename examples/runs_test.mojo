"""Count sign changes while skipping ties to a threshold."""

from datastructures import runs_test, median_runs_test


def main() raises:
    var errors: List[Float64] = [1, -1, 0, -1, -2, 3, 2, 1, -1]
    var signs = runs_test[4](errors, 0)
    var center = median_runs_test[4](errors)
    print(signs.above, signs.below, signs.runs, signs.p_value)
    print(center.runs, center.p_value)
