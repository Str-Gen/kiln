"""Keep a duplicate resource available for another key."""

from std.memory import OwnedPointer
from datastructures import PointerHashMap


def main() raises:
    var jobs = PointerHashMap[String, String, probe_width=16]()
    _ = jobs.insert("compile", OwnedPointer(String("debug")))
    var pending = Optional(OwnedPointer(String("release")))
    if not jobs.try_insert("compile", pending):
        _ = jobs.try_insert("package", pending)
    var old = jobs.replace("compile", OwnedPointer(String("test")))
    print(old[], jobs["compile"], jobs["package"])
