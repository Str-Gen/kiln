"""Apply a sorted index to several columns, then undo it."""
from datastructures import Permutation, apply_permutation, invert_permutation


def main() raises:
    var indices: List[Int] = [1, 3, 0, 2]
    var names: List[String] = ["cy", "amy", "dan", "ben"]
    var prices: List[Int32] = [5, 8, 3, 9]
    var plan = Permutation(indices)
    plan.apply(names)
    print(names, plan.gathered[4](prices))
    plan.apply_inverse(names)
    print(names)
    apply_permutation(prices, indices)
    print(prices, invert_permutation(indices))
