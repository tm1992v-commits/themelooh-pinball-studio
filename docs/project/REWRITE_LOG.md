# Rewrite log: replacing code we cannot license freely

*Italian version: [REWRITE_LOG.it.md](REWRITE_LOG.it.md). Last update: 27 December 2026. This is an engineering record, not legal advice.*

## Why this exists
TPS derives from Visual Pinball X (VPX). Its physics comes from there, under the GPL. Together with that code came some files by other authors
that have no clear licence, or a licence that is not free. **Some of those files are still in this repository.** We are removing them one by one.
The authors of the original files keep all credit for their work.

## Rules
1. A part is removed completely, not just switched off. If TPS needs it, we write a new one from scratch.
2. **Clean room.** One side describes what the old part does, by running it and measuring it; this side can also read the old code. The other side writes the new code and is not given the old one.
3. Table scripts must keep working unchanged, so the names they call stay the same. Everything else is ours.
4. A part is finished only after: the same results as the old one on known and hidden tests, a comparison of the two sources, an independent
   review, and a side-by-side check on a real table.
5. Everything is written down here, including mistakes and discarded versions.

## How the clean room works
- **Isolated environment.** The model that writes the code (DeepSeek) runs in a sandbox where the old files do not exist: not in the project, not in backups, not in earlier work logs. It is told not to search for them online or
  recall them from memory; this is an instruction, the sandbox does not block the network.
- **Description only.** It receives usage rules and measured timings, never the old source. For version 4 of the timer it also received the organisation to use, chosen by us to be different from the old one, and the timing rule declared below.
- **Hidden tests.** The writer sees some of the tests. The others are kept aside and run only after delivery.
- **Checks on every delivery.** Same behaviour first; then a comparison of the two sources, also with all names ignored, to detect a disguised copy.
- **Independent review** by a separate checker, asked to look for similarities and for different behaviour.
- **Records.** Instructions, full work logs with checksums, discarded versions and test results are kept.

## Who does what
The project owner decides and tests. The code is written with AI tools: one model (Claude) describes the behaviour and checks the result, another
one (DeepSeek) writes the new code in an isolated environment where the old files do not exist.

## Progress
| Date | Files to remove | What changed |
|---|---|---|
| 2026-12-27 | 457 | starting point of this public repository, after a file-by-file audit |

The number comes from an automatic check. It includes files we do not want to rely on and whole plugins that will go, not only files with licence problems. It must reach 0.

## Part 1.1: common timer (bench tests passed, real table still to do)
| Version | Result | Reason |
|---|---|---|
| 1 | discarded | passed the known test, failed 3 hidden ones: our description was incomplete |
| 2 | discarded | same behaviour in 10 tests out of 10 and judged "different, not a translation" by the reviewer, but two of our instructions revealed how the old code worked, not only what it did |
| 3 | discarded | 7 tests out of 17; its organisation was also too close to the old one |
| 4 | **passed the bench** | 18 tests out of 18 with the same results; organisation chosen by us to differ from the old one (event objects in a linked list) |

Source comparison of version 4 with all names ignored: 0.12 on a scale where 1 is identical; an unrelated script of ours scores 0.06. The only lines in common are basic words of the language, and the only names in common are
the ones table scripts must call and basic words of the language.

**Declared similarity:** the timing rule for repeated pulses on the same switch gives the same delays as the old timer, and we stated that rule explicitly to the writer. The independent review of version 4 judged it
"different", with this one rule taken from the old one. It also found four differences in limit cases: a request made while a switch is being turned off, or with the queue full, can exceed the limits of 5 and 50;
"31" as text and 31 as a number are now the same switch; a delay that is not a number gives its error later. We found none of these cases in the table scripts we searched. The new timer is not in this repository yet: it comes after the check on a real table.

## Known limits
- An AI model may remember public code from its training. We cannot rule that out; we can only compare the results, and we do.
  In the log of version 1 the model names the old timer and tries to recall its structure, then notes that it must not copy it. That version was discarded.
- Old files remain in the git history of this repository, even after they are removed from the current version.
