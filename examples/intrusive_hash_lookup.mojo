"""Resolve a job and inspect the slots that share its bucket."""

from datastructures import HashNode, IntrusiveHash


def main() raises:
    var rows = [
        HashNode(String("mail"), 8),
        HashNode(String("build"), 9),
        HashNode(String("test"), 4),
    ]
    var jobs = IntrusiveHash(Span(rows), buckets=2)
    for i in range(jobs.capacity()):
        _ = jobs.insert(i)
    var hit = jobs.find("build")
    if hit:
        print(jobs.value(hit.value()))
    var group = jobs.bucket("build")
    print(jobs.bucket_size(group))
    for slot in jobs.bucket_slots(group):
        print(jobs.key(slot))
