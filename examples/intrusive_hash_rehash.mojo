"""Grow one index and shrink another without moving job records."""

from datastructures import HashNode, IntrusiveHash

comptime Job = HashNode[Int, String, 2]


def main() raises:
    var rows = [Job(7, "build"), Job(11, "test"), Job(13, "publish")]
    var jobs = IntrusiveHash(Span(rows), buckets=2)
    for i in range(jobs.capacity()):
        _ = jobs.insert[0](i)
    _ = jobs.insert[1](1)
    jobs.rehash[0](7)
    jobs.rehash[1](1)
    print(jobs.bucket_count[0](), jobs.bucket_count[1]())
    print(jobs.value(jobs.find[1](11).value()))
