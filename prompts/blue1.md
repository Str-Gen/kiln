# Kiln persistent session on blue1

You own branch `astra/blue1` and SLICES host `blue1` exclusively.
Verify the branch. Stay in this worktree for the entire queue. Read
[shared.md](shared.md) and follow its working agreement for each assignment.
Work autonomously. Do not start a coordinator, spawn agents, access the
other SLICES host or wait for the other queue. Both sessions use nuccore
for Intel validation under the shared lock described in shared.md.

## Run in this order

1. [Build a regular-axis histogram](02-histogram.md)
2. [Implement a fixed-capacity vector](04-static-vector.md)
3. [Build one record store with two consistent indexes](06-multi-index.md)
4. [Add a fixed-capacity overwriting circular buffer](08-circular-buffer.md)
5. [Implement a one-to-one bidirectional map](10-bimap.md)
6. [Add point-to-point A* shortest paths](12-astar.md)
7. [Extend the dynamic R-tree with nearest-box queries](14-rtree-nearest.md)

## Execution and recovery

1. Inspect local commits, uncommitted changes and
   `profiling/blue1/progress.md` before starting. Create the ignored local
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
