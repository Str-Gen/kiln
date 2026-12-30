"""Allow a move-only job to change queues and keep its place on conflict."""
from datastructures import IndexedRecord, MultiIndex


@fieldwise_init
struct Job(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int

    var id: Int
    var queue: Int
    var input: List[UInt8]

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Int:
        return self.queue


def main() raises:
    var jobs = MultiIndex[Job]()
    _ = jobs.insert(Job(7, 0, [8, 2]))
    _ = jobs.insert(Job(8, 1, [9]))

    def advance(mut row: Job):
        row.id += 1
        row.queue += 1

    def restore(mut row: Job):
        row.id -= 1
        row.queue -= 1

    print(jobs.modify(7, advance, rollback=restore), jobs[7].queue)
    print(jobs.modify(8, advance, rollback=restore), jobs[9].queue)
    print(jobs.modify(7, advance, rollback=restore), jobs[8].input)
