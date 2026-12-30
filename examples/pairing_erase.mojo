"""Cancel one of two equal-priority jobs by its pre-merge handle."""
from datastructures import AddressablePairingHeap

comptime Job = Tuple[Int, String]


def earlier(a: Job, b: Job) -> Bool:
    return a[0] < b[0]


def main() raises:
    comptime Jobs = AddressablePairingHeap[Job, earlier]
    var inbox = Jobs()
    var ready = Jobs()
    var job = inbox.push((4, String("reminder")))
    _ = ready.push((4, String("meeting")))
    ready.meld(inbox)
    var cancelled = ready.erase(job)
    print(cancelled[1], ready.peek()[1], ready.contains(job))
