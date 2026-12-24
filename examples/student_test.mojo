"""Compare a mean, independent groups and paired observations."""

from datastructures import (
    Alternative,
    PooledVariance,
    one_sample_t_test,
    paired_t_test,
    two_sample_t_test,
)


def main() raises:
    var start: List[Float64] = [9, 12, 14, 11, 10, 13, 9]
    var end: List[Float64] = [10, 15, 13, 13, 12, 16, 11]
    var one = one_sample_t_test[4](end, 10, Alternative.greater)
    var independent = two_sample_t_test[4](end, start)
    var pooled = two_sample_t_test[4](end, start, PooledVariance())
    var paired = paired_t_test[4](end, start)
    print(one.statistic, one.p_value)
    print(independent.degrees_of_freedom, pooled.degrees_of_freedom)
    print(paired.statistic, paired.p_value)
