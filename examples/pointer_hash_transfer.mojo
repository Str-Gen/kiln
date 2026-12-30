"""Move one named job and then every nonconflicting job."""

from std.memory import OwnedPointer
from datastructures import PointerHashMap


def main() raises:
    var pending = PointerHashMap[String, Int]()
    var running = PointerHashMap[String, Int, probe_width=16]()
    for name in [String("build"), String("test"), String("lint")]:
        _ = pending.insert(name.copy(), OwnedPointer(1))
    _ = running.insert("test", OwnedPointer(2))
    print(running.transfer(pending, "build"))
    print(running.merge(pending))
    print(len(running), len(pending), running["test"], pending["test"])
