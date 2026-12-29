from datastructures import SummationCondition


def main() raises:
    var left = SummationCondition()
    var right = SummationCondition()
    var xs: List[Float64] = [1e30, 2, 1]
    left.extend[4](xs)
    right.push(-1e30)
    left.merge(right)
    print(len(left), left.sum(), left.l1_norm(), left.condition_number())
