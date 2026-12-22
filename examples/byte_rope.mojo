"""Split, splice and share binary documents."""

from datastructures import ByteRope


def main() raises:
    var input = ByteRope([75, 105, 108, 110])
    var head, tail = input.split(2)
    var edited = head.concat(ByteRope([0, 255])).concat(tail)
    print(len(edited), edited.get(3))
    print(edited.to_list())
    print(edited.replace(2, 4, ByteRope()).to_list())
    print(input.to_list())
