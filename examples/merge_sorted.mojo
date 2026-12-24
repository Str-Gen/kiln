"""Merge sorted telemetry streams or preserve custom record priority."""
from datastructures import merge_sorted


def main():
    var a: List[Int] = [1, 3, 5, 7, 9]
    var b: List[Int] = [2, 4, 6, 8, 9]
    print(merge_sorted[4](a, b))
    var left: List[String] = ["aa", "cc", "ddd"]
    var right: List[String] = ["a", "bb", "fff"]
    print(
        merge_sorted(
            left, right, lambda x, y: x.byte_length() < y.byte_length()
        )
    )
