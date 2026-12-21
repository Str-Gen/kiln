# Select an order statistic and the smallest k records

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Add nth_element for mutable spans and a small
top-k API built on it. Show retrieving the ten lowest-latency samples
without sorting a million records. Distinguish this one-shot operation
from maintaining a dynamic OrderStatisticTree.

- Define a zero-based rank and the partition postcondition on both sides.
  Reject invalid ranks before mutation. For the smallest k allow zero
  through n. Specify sorted versus partitioned output, ties, mutation and
  ownership. Support projection by a captured key and descending comparison.
  Avoid undocumented stability or a requirement that payloads be comparable.
- Use three-way partitioning for equal keys. Target worst-case O(n) selection
  with a deterministic linear fallback such as median of medians. Charge
  actual partition work against a linear budget before switching. A recursion
  depth cap alone cannot prove this bound. Account for stack and scratch.
  Sorted output can spend an additional O(k log(k+1)) on the selected prefix.
- In the native suite fully sort an independent copy using Mojo sort. Check
  rank, partition predicates and exact preservation of row IDs. For top-k
  compare key multiplicities and verify boundary ties. Run Boost.Range
  nth_element and partial_sort on the overlapping domains. Never require
  an identical unspecified partition layout.
- Test every rank on short permutations, repeated values, sorted, reverse,
  organ-pipe, sawtooth and adversarial pivot inputs. Force the fallback,
  count comparisons and moves, and check guard elements around subspans.
  Benchmark k near 1, the median and n. Evaluate SIMD classification on
  primitive keys only if it preserves the partition and scratch contract.
