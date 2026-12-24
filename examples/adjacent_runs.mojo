"""Run-length encode without combining separated copies."""
from datastructures import adjacent_runs


def main():
    var bytes: List[UInt8] = [7, 7, 0, 0, 0, 7, 2, 2, 2, 2, 1]
    for run in adjacent_runs[8](bytes):
        print(run.representative, run.count)
    var rows: List[String] = ["aa", "bb", "c", "dd"]
    for run in adjacent_runs(
        rows, lambda a, b: a.byte_length() == b.byte_length()
    ):
        print(run.representative, run.count)
