"""Keep a callable with a fixed prefix and a tuple-shaped input."""
from std.memory import OwnedPointer
from datastructures import bind_front, fused


def line(path: String, key: Int, bytes: OwnedPointer[Int]) -> String:
    return path + "/" + String(key) + " " + String(bytes[])


def main() raises:
    var render = fused(bind_front(line, (String("batch"),)))
    var row = (Int(27), OwnedPointer(512))
    print(render(row))
    row[1][] += 1
    print(render(row))
