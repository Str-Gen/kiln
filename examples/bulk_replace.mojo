from datastructures import IndexedRecord, MultiIndex


@fieldwise_init
struct Job(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var id: Int
    var priority: Int

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Int:
        return self.priority


def main() raises:
    var jobs = MultiIndex[Job]()
    _ = jobs.insert(Job(7, 2))
    _ = jobs.insert(Job(9, 3))
    var swapped: List[Job] = [Job(9, 4), Job(7, 4)]
    print(jobs.replace_many([7, 9], swapped^))
    for job in jobs.range(4, 5):
        print(job.id)  # 9 then 7, preserving the original row tickets
