from datastructures import SparseVector, SparseVectorEntry as Entry


def main() raises:
    var rows: List[Entry] = [Entry(2, 1.5), Entry(4, -2)]
    var cols: List[Entry] = [Entry(999_999_999, 4)]
    var x = SparseVector(5, rows)
    var y = SparseVector(1_000_000_000, cols)
    var a = x.outer(y, max_bytes=80)
    print(a.rows(), a.cols(), a.nnz(), a[4, 999_999_999])
