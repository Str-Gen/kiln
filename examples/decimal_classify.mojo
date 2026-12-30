"""Count decimal measurements, retaining diagnostic categories."""

from std.collections import ImmSpan
from datastructures import ExtendedDecimal64 as D, decimal_class_counts


def main() raises:
    var data = [
        D.parse("-0.00"),
        D.parse("1e-398"),
        D.parse("2.30"),
        D.nan(5),
        D.infinity(),
    ]
    var counts = decimal_class_counts[4](ImmSpan(data))
    print(counts.normals, counts.subnormals, counts.quiet_nans)
    debug_assert(counts.zeros == 1 and counts.infinities == 1)
