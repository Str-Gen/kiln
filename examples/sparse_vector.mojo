from datastructures import SparseVector, SparseVectorEntry as Entry


def main() raises:
    var pairs: List[Entry] = [Entry(9, 3), Entry(1, -2), Entry(9, 4)]
    var x = SparseVector(1_000_000_000, pairs)
    print(len(x), x.nnz(), x[9], x[8])
    for k in range(x.nnz()):
        print(x.indices()[k], x.values()[k])
