"""Dense membership and bulk intersection over a runtime-sized universe."""
from datastructures import DynamicBitSet


def main() raises:
    var active = DynamicBitSet(130)
    active.set(0)
    active.set(64)
    active.set(129)
    var allowed = DynamicBitSet(130, True)
    allowed.reset(64)
    var selected = active & allowed
    print("selected:", selected.count())
    selected.shift_right(1)
    print("contains 128:", selected.test(128))
    selected.resize(193, True)
    print("after growth:", selected.count())
