"""One- and two-sample mean tests with known population variances."""

from datastructures import Alternative, one_sample_z_test, two_sample_z_test


def main() raises:
    var east: List[Float64] = [47, 49, 53, 52, 48]
    var west: List[Float64] = [51, 52, 54, 49]
    var one = one_sample_z_test[4](east, 9, 50)
    var two = two_sample_z_test[4](east, west, 9, 4, Alternative.less)
    print(one.statistic, one.p_value)
    print(two.statistic, two.p_value)
