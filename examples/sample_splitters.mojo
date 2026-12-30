"""Choose reusable bounds, including equal cuts."""
from datastructures import SampleSplitters


def main() raises:
    var requests = [12, 4, 3, 9, 3, 1, 3, 17, 3]
    var plan = SampleSplitters[Int](requests, 3)
    print(plan.bucket_count())
    for cut in plan.cuts():
        print(cut)
