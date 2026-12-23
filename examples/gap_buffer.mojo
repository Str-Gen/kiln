"""Edit binary data at a cursor and inspect both runs."""
from datastructures import GapBuffer


def main() raises:
    var g = GapBuffer([65, 67, 255])
    _ = g.move_to(1)
    var moved = g.insert(66)
    print("relocated bytes", moved)
    print("cursor and text", g.cursor(), g.to_list())
    _ = g.move_to(3)
    g.delete_after()
    print("after deletion", g.to_list())
