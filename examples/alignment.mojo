from datastructures import (
    checked_align_up,
    checked_align_down,
    alignment_padding,
)


def main() raises:
    print(checked_align_down(67, 16))
    print(alignment_padding(67, 16))
    print(checked_align_up(67, 16))
