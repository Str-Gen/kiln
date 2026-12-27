"""Reuse one pattern and refer to an argument twice."""
from datastructures import PositionalFormat


def main() raises:
    var report = PositionalFormat("%2% used %1%%% of %2%")
    print(report.format(25, "disk"))
    print(report.format(60, "memory"))
