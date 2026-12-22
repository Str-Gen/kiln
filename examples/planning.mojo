"""Read each plan in original input coordinates."""

from datastructures import (
    Booking,
    assign_rooms,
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
    var bookings: List[Booking] = [
        Booking(2, 6),
        Booking(0, 2),
        Booking(0, 6),
        Booking(4, 4),
    ]
    var plan_rooms = assign_rooms(bookings)
    print(plan_rooms.count, plan_rooms.rooms)
