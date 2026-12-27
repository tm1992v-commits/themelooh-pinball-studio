# Rewrite log: replacing code we cannot license freely

*Italian version: [REWRITE_LOG.it.md](REWRITE_LOG.it.md). Last update: 27 December 2026. This is an engineering record, not legal advice.*

## Why this exists
TPS derives from Visual Pinball X (VPX). Its physics comes from there, under the GPL. Together with that code came some files by other authors
that have no clear licence, or a licence that is not free. **Some of those files are still in this repository.** We are removing them one by one.
The authors of the original files keep all credit for their work.

## Rules
1. A part is removed completely, not just switched off. If TPS needs it, we write a new one from scratch.
2. **Clean room.** One side observes the old part from the outside and describes what it does. The other side writes the new code and is not given the old one.
3. Table scripts must keep working unchanged, so the names they call stay the same. Everything else is ours.
4. A part is finished only after: the same results as the old one on known and hidden tests, a comparison of the two sources, an independent
   review, and a side-by-side check on a real table.
5. Everything is written down here, including mistakes and discarded versions.

## Who does what
The project owner decides and tests. The code is written with AI tools: one model (Claude) describes the behaviour and checks the result, another
one (DeepSeek) writes the new code in an isolated environment where the old files do not exist.

## Progress
| Date | Files to remove | What changed |
|---|---|---|
| 2026-12-27 | 457 | starting point of this public repository, after a file-by-file audit |

The number comes from an automatic check. It includes files we do not want to rely on and whole plugins that will go, not only files with licence problems. It must reach 0.

## Part 1.1: common timer (in progress)
| Version | Result | Reason |
|---|---|---|
| 1 | discarded | passed the known test, failed 3 hidden ones: our description was incomplete |
| 2 | discarded | same behaviour in 10 tests out of 10 and judged "different, not a translation" by the reviewer, but two of our instructions revealed how the old code worked, not only what it did |
| 3 | in progress | from scratch, using only usage rules and measured timings |

## Known limits
- An AI model may remember public code from its training. We cannot rule that out; we can only compare the results, and we do.
- Old files remain in the git history of this repository, even after they are removed from the current version.
