# Kiln Boost expansion working agreement

Run the **expansion only** in the current worktree. Read AGENTS.md,
prompts/shared.md, docs/kiln.md, docs/roadmap.md and docs/references.md.
Use the original branch prompt for machine restrictions and recovery.
Replace its numbered assignment list with the expansion queue supplied
with this agreement. Preserve the original queue and its checkpoints.
Do not start a coordinator, spawn agents, access the other worktree or
host, change shared configuration, switch branches, push or merge.

## Start and resume

1. Run `git branch --show-current`, `git status --short` and
   `git log -12 --oneline` before editing. Require the exact branch on
   your queue. Use only its matching AMD alias and the shared Intel lock.
   Recheck the lease and load using the shared protocol. Honor overrides.
2. Read or create the ignored `profiling/<alias>/expansion.md`.
   Inspect the actual package, tests and commit history before deciding
   what remains. A planning entry or old benchmark alone proves nothing.
   If a capability already exists, verify it and fill the specific gaps.
   Preserve unrelated edits. Do not redo the original fifteen tasks.
3. Proceed top to bottom through all eight waves without waiting for
   the other session. One ID is one independently reviewable feature.
   Keep the worktree buildable between IDs. No stage depends on a merge.
   Where a local prerequisite is missing, use a small local adapter over
   the existing package or pinned stdlib. If that would require duplicating
   a large feature, record a dependency and continue independent IDs.
4. For each ID record base and verified commits, scope, commands, results,
   raw evidence paths, dedicated AMD scratch directory, issues and next action.
   Keep machine access details out of Git. Resume the first unfinished ID.
   Revisit deferred checks before stopping. Never label an unrun comparison
   or unavailable architecture verified.

## Per-assignment prompt

Treat each entry's contract, oracle and Boost header as part of this prompt.
Apply **all** of prompts/shared.md for every ID. In particular:

- Write the desired public example first, including one boundary case.
  Inspect existing APIs, the pinned Mojo stdlib and the referenced Boost
  code. Choose the smallest useful API. Define ownership, invariants,
  failure and invalidation, empty inputs, integer ranges and element costs.
  Justify bounds and record any tradeoff against the requested target.
- Write failing native contracts, then implement the scalar baseline.
  Put lasting tests in the default suite. Use the specified independent
  model and directly compare matching stdlib operations. Cover adversarial
  distributions and deterministic traces. For numeric results justify
  tolerances, condition limits and nonfinite handling. For nonunique
  answers verify the witness independently before comparing objectives.
- Use the linked header as an inspection starting point. Planning pins
  refer to [Boost 0a88d6c4](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
  under the Boost Software License 1.0. At implementation time resolve
  upstream HEAD and its actual gitlinks as required by the shared protocol,
  or record why the 1.93.0 fallback was needed. Check symbol, prerequisites
  and semantic intersection. Keep C++ and notices under ignored sources/.
  Record URL, revisions, files, license, compiler, adapter, seed, exact
  replay procedure and differences in tracked reference docs. Defer any
  unsupported external case explicitly. Keep the shipped library pure Mojo.
- Run a separate Boost trace on matching inputs. Measure only comparable
  operations. Include small, representative and adversarial sizes, count
  comparisons or allocations where relevant, and separate setup and reuse.
  Consider SIMD on contiguous hot loops, including partial vectors and
  misalignment. Justify scalar-only choices. No implicit threading.
- On both hosts verify matching source hashes and compiler pin. Run locked
  Pixi formatting, component tests, examples, build, an independent consumer
  with `-I build` and full tests before handoff. Serialize Intel builds, tests
  and complete timing comparisons under `$HOME/.kiln-cpu.lock`. Preserve
  pixi.lock. Never alter host settings or a lease. Record contention.
- Inspect the staged diff, run `git diff --cached --check` and commit
  verified increments locally. Include the ID in the commit body. Keep
  each feature's tests, docs, example and benchmarks in separate files.
  Use a branch-specific reference appendix linked from docs/references.md.
  Reserve shared edits for package exports, task registration, documentation
  links and proven shared abstractions. Avoid bulk reformatting unrelated files.

## Workload selection

Use at least one realistic example per ID. The following are starting
points for measurements. Adapt sizes to the algorithm and available memory.
Record values actually used, including why a case was infeasible.

| Family | Suggested inputs | Evidence beyond elapsed time |
|---|---|---|
| Ranges, codecs and sorting | Empty, singleton, vector boundaries, 4099 and 1048579 elements. Include sorted, skewed and common-prefix cases as relevant. | Live output size, capacity, copies or bytes read per element |
| Stateful collections | A short exhaustive trace and a seeded mixed trace with growth, deletions and failed mutations | Peak live records, moves, rehashes, identity and rollback checks |
| Graphs | Exhaust small graphs where feasible. Add paths, stars, disconnected, sparse and dense inputs. Scale cubic algorithms separately. | Vertices and edges examined, frontier size, validated certificate or objective |
| Geometry and indexes | Uniform, clustered, overlapping and degenerate inputs. Include a query returning nearly everything. | Exact predicate limits, candidates visited, output count and index size |
| Statistics and numerics | Exact fixtures, offset data, singular cases and a size or tolerance sweep | Absolute and relative error, evaluation count, convergence or failure status |

For compiled Boost modules such as Charconv or JSON, build the matching
revision under ignored sources/ and record link flags. Never link the Mojo
package or default tests to those artifacts. Exact outputs, acceptable
alternative witnesses and approximate numerical answers need different
comparisons. State the decision rule before collecting results.

## Handoff

At each wave record a local status table with ID, implemented operations,
stdlib coverage, Boost coverage, both CPU results, measured decisions,
commit and remaining gaps. Continue immediately. At the end report exact
commits, validation commands, blockers, unsupported cases, platforms and
shared-file integration notes. Stop on completion or exhaustion of authorized
work. No automatic publication or recurring jobs.
