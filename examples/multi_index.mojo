"""Look up a job by ID and visit priorities in [2, 5)."""

from datastructures import IndexedRecord, MultiIndex


@fieldwise_init
struct Job(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int

    var id: Int
    var priority: Int
    var name: String

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Int:
        return self.priority


def main() raises:
    var jobs = MultiIndex[Job]()
    _ = jobs.insert(Job(7, 4, "compile"))
    _ = jobs.insert(Job(9, 2, "format"))
    print(jobs[7].name)
    for job in jobs.range(2, 5):
        print(job.id, job.name)
