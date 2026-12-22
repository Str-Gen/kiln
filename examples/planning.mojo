"""Read each plan in original input coordinates."""

from datastructures import (
    WeightedJob,
    weighted_schedule,
)


def main() raises:
    var jobs: List[WeightedJob] = [
        WeightedJob(2, 6, 5),
        WeightedJob(0, 2, 4),
        WeightedJob(0, 6, 8),
    ]
    var plan = weighted_schedule(jobs)
    print(plan.reward, plan.jobs)  # 9, [1,0]
