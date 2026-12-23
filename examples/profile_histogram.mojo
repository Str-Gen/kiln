"""Report elapsed-time statistics within request size intervals."""
from datastructures import ProfileHistogram


def main() raises:
    var first = ProfileHistogram([0.0, 128.0, 512.0])
    var rest = first.copy()
    first.fill(64, 7.0)
    rest.fill(100, 9.0)
    rest.fill(256, 12.0)
    first.merge(rest)
    for i in range(len(first)):
        var bin = first[i]
        if bin.count():
            print(i, bin.mean().value())
        if bin.count() > 1:
            print("sample variance", bin.sample_variance().value())
