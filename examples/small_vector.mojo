"""A short candidate buffer with a predictable allocation threshold."""
from datastructures import SmallVector


def main() raises:
    var candidates = SmallVector[String, 2]()
    candidates.append("north")
    candidates.append("east")
    print("inline:", candidates.is_inline(), "capacity:", candidates.capacity())
    candidates.append("south")
    print("inline:", candidates.is_inline(), "capacity:", candidates.capacity())
    candidates[0] = "west"
    var saved = candidates.copy()
    while len(candidates):
        print(candidates.pop())
    print("saved:", len(saved), "first:", saved[0])
