from datastructures import CSRMatrix, SparseEntry, MultiArray, csr_dense


def main() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 2),
        SparseEntry(0, 1, -1),
        SparseEntry(1, 1, 3),
    ]
    var a = CSRMatrix(2, 2, entries)
    var samples = MultiArray[Float64, 2]([2, 5], fill=0, padding=3)
    for i in range(5):
        samples[0, i] = Float64(i)
        samples[1, i] = Float64(1 + 2 * i)
    print(csr_dense[4](a, samples.view().matrix()))
