"""Keep the last three events and hand the displaced one to the caller."""

from datastructures import CircularBuffer


def main() raises:
    var history = CircularBuffer[String](3)
    _ = history.append("queued")
    _ = history.append("started")
    _ = history.append("built")
    if case .some(evicted) = history.append("tested"):
        print("evicted", evicted)
    for event in history:
        print(event)
