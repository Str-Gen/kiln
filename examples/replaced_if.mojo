from datastructures import replaced_if, filtered


def main():
    var x: List[Int] = [-4, 0, 9, 0, 7, -2]
    var nonzero = filtered(x, lambda v: v != 0)
    var clipped = replaced_if(nonzero^, lambda v: v < 0, 0)
    print(clipped.collect())
