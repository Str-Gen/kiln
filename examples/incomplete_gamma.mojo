"""An upper quantile and both tails without subtracting from one."""
from datastructures import gamma_tails, gamma_q_inv, gamma_tails_many


def main() raises:
    var threshold = gamma_q_inv(2, 1e-24)
    var tails = gamma_tails(2, threshold)
    print(threshold, tails.lower, tails.upper)
    var shapes: List[Float64] = [0.5, 1, 2, 10, 1024]
    var values: List[Float64] = [1, 2, 2, 5, 1024]
    var batch = gamma_tails_many[4](shapes, values)
    for result in batch:
        print(result.lower, result.upper)
