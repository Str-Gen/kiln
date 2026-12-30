"""Sort tickets by severity, preserving arrival order within each level."""

from datastructures import SampleOrder, sample_sort_by


struct Severity(SampleOrder):
    comptime Key = Tuple[Int, String]

    @staticmethod
    def less(a: Self.Key, b: Self.Key) -> Bool:
        return a[0] > b[0]


def main() raises:
    var tickets: List[Severity.Key] = [(2, "alpha"), (4, "beta"), (2, "gamma")]
    sample_sort_by[Severity](tickets)
    for ticket in tickets:
        print(ticket[0], ticket[1])
