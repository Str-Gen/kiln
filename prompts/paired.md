# GPT‑6.3 Astra persistent session on two Kiln worktrees

Use this entry point when the user requests **one session** on both machines.
The session edits both worktrees. Only the build, comparison and test processes
run concurrently. Do not start subagents, a coordinator or a scheduled task.

## Paste into the session

> Continue Kiln in persistent mode. Read AGENTS.md, prompts/paired.md and
> prompts/shared.md. Check both worktrees and the active leases first. Keep
> astra/blue0 and astra/blue1 independent. Verify blue0 on blue0 and blue1 on
> blue1. Resume each first unfinished item from the commits, source and raw
> logs. Use the pinned Mojo toolchain and the mojo-syntax skill. While one
> machine builds or tests an immutable candidate, advance the other queue.
> Commit reviewed increments locally, preserve the original checkout and
> keep going through the next priority. Extend an exhausted queue from the
> Boost inventory. Do not push or change leases.

## Route by worktree

| Worktree | Local branch | Verification host | Source of work | Checkpoint |
|---|---|---|---|---|
| kiln-blue0 | astra/blue0 | blue0 | [F001–040](f-series.md), [F041–080](f-continuation.md), [F081–120](f-next.md), [F121–168](f-extensions.md), [F169–208](f-adapters.md) | profiling/blue0/horizon.md |
| kiln-blue1 | astra/blue1 | blue1 | [E001–144](e-series.md), [E145–192](e-next.md), [E193–232](e-extensions.md), [E233–264](e-numerics.md) after D128 | profiling/blue1/E.md |

In paired mode the table determines which host runs each candidate. The
older single-session prompts describe historical additional CPU checks.
Use the user's current host selection. Keep supplemental checks labeled
by CPU. A local pass cannot close a missing run on either assigned host.

1. For **each** worktree check branch, short status, recent commits, tree ID
   and the latest checkpoint. Inspect any dirty files before editing. A stale
   log or a staged change alone establishes no result. Recover a completed
   run by checking its exit status, input hashes, test counts and failures.
   Keep the shared checkout intact. See [setup](README.md) for missing trees.
2. Check both leases via the SLICES helper on the launch machine, including
   names, physical hosts, expiration in UTC and current load. Verify host
   keys, use an existing login and create private scratch space. Follow
   [connection and resource rules](shared.md#operating-persistently).
3. Keep the two queues disjoint. Use separate library modules, test names,
   example tasks, benchmark drivers and evidence directories. Add E and F
   tasks to their respective groups. Keep shared manifest, export, README
   and reference edits small and in separate sections. Check for cross-tree
   integration conflicts without changing either branch.
4. Work on one small public contract at a time. Review the matching stdlib
   and pinned Boost files, write an example and a failing model test, then
   implement the scalar path. Specialize real operations or policies with
   traits and compile-time parameters. Evaluate SIMD across independent
   elements, records or lanes. Exercise unaligned spans and width one. Where
   a dependency prevents safe grouping, explain it and measure alternatives.
5. Freeze the candidate before submitting it. Archive the reviewed Git tree
   or record a manifest of every candidate source. Verify hashes after
   transfer. Never reuse the other branch's package, comparison executable
   or result. Build on the target with the pinned lock. Keep ignored C++
   harnesses outside the clean native run. Follow the [evidence checklist](shared.md#evidence-and-completion).
6. While a clean suite runs, inspect evidence or implement the next item in
   the other tree. A new edit belongs to the next snapshot. Avoid competing
   jobs on a timing host. Capture failures, diagnose and rerun affected
   checks on the corrected snapshot. Before committing, inspect the staged
   diff and check whitespace, the lock, task reachability and package imports.
7. Update the checkpoint after each milestone. Include ID, commit and tested
   tree or manifest, host and scratch directory, commands, results, unresolved
   differences and the next concrete action. Copy logs to the launch machine
   before expiry. Record inaccessible hosts as pending, continue independent
   work and retry when access changes. Never report cross-compilation as a run.

## Resume after a context change

Keep one compact entry per active wave in each ignored checkpoint. Use
the following fields so the newest entry is enough to locate the evidence.

| Field | Record |
|---|---|
| Identity | UTC time, branch, IDs, commit or candidate manifest, lock hash |
| Execution | Host, lease end, run directory, command, status file and log |
| Evidence | Completed checks and counts, failures, smallest reproducer |
| Next | First unresolved check on this host and the next editable file |

Start with the two current entries, Git status and actual job state.
If a run is alive, follow its log and continue work on the other tree.
If it stopped, check the exit code and source hashes before reusing data.
If the source changed, retain the prior results under the old identity.
Read only the relevant roadmap rows and review sections after the initial
audit. Keep a pending host check attached to its original candidate even
as work advances to the next row.

## Keep the queue useful

At each fourth item review the public examples, duplicated algorithms, shared
policies, compile time, package growth, native suite and machine coverage.
At exhaustion, inspect a fresh Boost HEAD and compare the headers with current
exports, existing models, prior work and the other queue. Rank omissions by
usefulness for ordinary programs and programming challenges. Favor broad
reuse, precise contracts, independent verification and measurable SIMD work.
Record the chosen group and pinned links in a roadmap, then start its first
item. Keep unsupported comparisons and platform gaps explicit.

For a restart, give the next session the two branch tips, the last passing
source identities, raw log paths, active process status and next IDs. Keep
credentials, access commands and machine-specific scratch paths out of Git.
