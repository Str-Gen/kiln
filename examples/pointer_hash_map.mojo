"""Move a hash table of unique owners and grow it without relocating values."""

from std.memory import OwnedPointer, Pointer
from datastructures import HashMap, PointerHashMap


def main() raises:
    var pending = HashMap[String, OwnedPointer[String]]()
    var job = OwnedPointer(String("compile"))
    var address = Int(job.ptr())
    _ = pending.insert("build", job^)
    var jobs = PointerHashMap(pending^)
    jobs.reserve(4096)
    jobs["build"] += " docs"
    print(jobs["build"], Int(Pointer(to=jobs["build"])) == address)
