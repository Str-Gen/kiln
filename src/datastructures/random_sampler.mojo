"""Sampling into caller-owned storage in stream order."""

from std.collections import MutSpan
from .continuous_distribution import DistributionError
from .random_engines import RandomWordEngine


trait RandomSampler:
    """A read-only sampling policy with an explicitly borrowed word stream.

    A sample consumes only the caller's engine and owns its result.
    Implementations specify the distribution, draws and error bounds.
    """

    comptime Output: Movable & Deinitable

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Self.Output:
        """Return the next draw. A failed operation may advance the engine."""
        ...

    def sample_into[
        E: RandomWordEngine
    ](
        self, mut engine: E, output: MutSpan[Self.Output, _]
    ) raises DistributionError:
        """Replace each element in order. Retain neither argument.

        Exactly the same stream and results as repeated calls to sample.
        No draws for an empty span. If sampling fails, earlier results
        stay written and the failing element and suffix are untouched.
        O(n) overhead and O(1) scratch beyond draws and replacements.
        """
        for i in range(len(output)):
            output[i] = self.sample(engine)
