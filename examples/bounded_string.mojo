from datastructures import BoundedString


def main() raises:
    var tag = BoundedString[8]()
    tag.append("log".as_bytes())
    tag.append("-2026".as_bytes())
    print(len(tag), tag.capacity())
    tag.erase(3, 8)
    print(tag[0])
