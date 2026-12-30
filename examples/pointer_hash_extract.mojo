"""Extract a job without losing its allocation or its stored name."""

from std.memory import OwnedPointer
from datastructures import PointerHashMap


def main() raises:
    var jobs = PointerHashMap[String, Int]()
    _ = jobs.insert("test", OwnedPointer(17))
    var found = jobs.extract_entry("test")
    if found:
        var job = found.take()
        print(job.key, job.value[], len(jobs))
    print(Bool(jobs.extract("missing")))
