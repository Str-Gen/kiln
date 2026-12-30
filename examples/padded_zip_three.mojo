"""Fill missing cells without extending any input."""

from std.collections import ImmSpan
from datastructures import padded_zip_three


def main() raises:
    var names: List[String] = ["Ann", "Bo", "Cam"]
    var team: List[Int] = [4, 7]
    var active: List[Bool] = [True]
    var rows = padded_zip_three(
        ImmSpan(names),
        ImmSpan(team),
        ImmSpan(active),
        fills=(String("?"), 0, False),
    )
    for name, group, present in rows:
        print(name, group, present)
