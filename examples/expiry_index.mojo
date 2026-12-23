from datastructures import ExpiryIndex


def main() raises:
    var jobs = ExpiryIndex[String]()
    _ = jobs.schedule("render", 5)
    _ = jobs.schedule("save", 8)
    _ = jobs.schedule("render", 8)
    print(jobs.expire(5))
    print(jobs.expire(8))  # save, render
