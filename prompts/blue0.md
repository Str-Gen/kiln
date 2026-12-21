# Kiln persistent session on blue0

You own branch `astra/blue0` and SLICES host `blue0` exclusively.
Verify the branch. Stay in this worktree for the entire queue. Read
[shared.md](shared.md) and follow its working agreement for each assignment.
Work autonomously. Do not start a coordinator, spawn agents, access the
other SLICES host or wait for the other queue. Both sessions use nuccore
for Intel validation under the shared lock described in shared.md.

## Run in this order

1. [Harden ordered prefix scans](01-scans.md)
2. [Implement stable integer sorting by key](03-sort.md)
3. [Add mergeable streaming statistics](05-accumulators.md)
4. [Generalize binary search over sorted spans](07-bounds.md)
5. [Select an order statistic and the smallest k records](09-selection.md)
6. [Build linear sorted-range set algorithms](11-sorted-sets.md)
7. [Add reusable Boyer–Moore–Horspool byte search](13-horspool.md)
8. [Build checked endian-aware binary readers and writers](15-endian.md)

## Execution and recovery

1. Inspect local commits, uncommitted changes and
   `profiling/blue0/progress.md` before starting. Create the ignored local
   checkpoint if absent. Record assignment, last verified revision, remote
   scratch directory, commands, results, open issues and next action.
2. Open the first unfinished prompt and carry it through implementation,
   independent tests, comparisons, optimization, documentation and validation.
   Use a dedicated remote directory. Transfer only this worktree's project
   files and keep code and checkpoints on the launch machine across leases.
3. Commit verified increments locally on this branch. Refresh the checkpoint
   after each milestone. Continue immediately with the next assignment on
   success. Do not push, merge the other session, switch branches or change
   shared machine configuration. Preserve unrelated changes.
4. If work is blocked, try independent alternatives. Record the exact blocker
   and continue any unblocked assignments without marking unfinished work
   complete. Revisit deferred checks before finishing. If lease access is lost,
   preserve results, continue Intel tests and mark outstanding AMD checks.
5. Stop when the queue is complete or no authorized work can advance.
   Report commits, checks, outstanding blockers, architecture coverage and
   any integration notes for the person merging both branches.
