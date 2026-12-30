"""A bounded queue hands displaced allocations back to its caller."""
from std.memory import OwnedPointer
from datastructures import PointerCircularBuffer


def main() raises:
    var recent = PointerCircularBuffer[String](2)
    for name in ["alpha", "beta", "gamma"]:
        var displaced = recent.append(OwnedPointer(String(name)))
        if displaced:
            print("evicted", displaced.value()[])
    recent[0] += "!"
    var oldest = recent.popleft()
    print(oldest[], recent[0])
