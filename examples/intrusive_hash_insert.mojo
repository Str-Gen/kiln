"""Track two work queues sharing the same job records."""

from datastructures import HashNode, IntrusiveHash

comptime Job = HashNode[Int, String, 2]


def main() raises:
    var rows = [Job(7, "build"), Job(11, "test"), Job(7, "retry")]
    var jobs = IntrusiveHash(Span(rows), buckets=3)
    print(jobs.insert[0](0), jobs.insert[0](2))
    _ = jobs.insert[1](0)
    _ = jobs.insert[1](1)
    jobs.unlink[0](0)
    print(jobs.insert[0](2), jobs.linked[1](0))
    print(jobs.size[0](), jobs.size[1]())
