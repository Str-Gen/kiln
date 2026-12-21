"""Report ten fastest observations from a million samples."""

from datastructures import smallest_k


@fieldwise_init
struct Sample(Movable):
    var latency_us: Int
    var request_id: Int


def main() raises:
    var samples = List[Sample](capacity=1_000_000)
    for i in range(1_000_000):
        samples.append(Sample(10 + (i * 65537) % 1_000_003, i))
    var best = smallest_k[sorted=True](
        samples, 10, key=lambda x -> Int: x.latency_us
    )
    for i in range(len(best)):
        print(best[i].request_id, best[i].latency_us)
