from datastructures import SparseTable, IntMin, IntMax


def main() raises:
    var values: List[Int] = [8, 3, 9, 1, 6]
    var minima = SparseTable[IntMin](values)
    var maxima = SparseTable[IntMax](values)
    print("Minimum [1,4):", minima.query(1, 4))  # 1
    print("Maximum [1,4):", maxima.query(1, 4))  # 9
