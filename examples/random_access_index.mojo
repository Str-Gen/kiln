from datastructures import RandomAccessIndex


def main() raises:
    var jobs = RandomAccessIndex[String, Int]()
    _ = jobs.append("render", 20)
    _ = jobs.append("save", 10)
    var save = jobs.handle("save")
    jobs.relocate(save, 0)
    print(jobs.key_at(0), jobs[0])
    jobs.reorder([1, 0])
    print(jobs.index(save), jobs.lookup("save"))
