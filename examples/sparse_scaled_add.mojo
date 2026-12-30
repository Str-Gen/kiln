from datastructures import SparseVector, SparseVectorEntry as Entry


def main() raises:
    var left: List[Entry] = [Entry(2, 1), Entry(9, 3)]
    var right: List[Entry] = [Entry(9, 6), Entry(11, -1)]
    var x = SparseVector(12, left)
    var y = SparseVector(12, right)
    var difference = x.scaled_add(y, alpha=2, beta=-1)
    print(difference.nnz(), difference[2], difference[9], difference[11])
