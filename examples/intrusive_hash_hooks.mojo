"""Prepare two independent hash indices over one batch of records."""

from datastructures import HashNode, IntrusiveHash

comptime Job = HashNode[Int, String, 2]


def main() raises:
    var rows = [Job(7, "build"), Job(11, "test")]
    var jobs = IntrusiveHash(Span(rows), buckets=5)
    print(jobs.capacity(), jobs.bucket_count[0](), jobs.bucket_count[1]())
    jobs.value(0) += " docs"
    print(jobs.key(0), jobs.value(0))
    _ = jobs^
    print(rows[0].bound(), rows[0].value)
