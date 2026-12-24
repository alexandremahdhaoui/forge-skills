---
name: review
description: This skill should be used when reviewing a batch another agent built. Load it before reading any diff. Use it for every review, even a one file change, even when the builder reports every gate green.
version: 0.4.0
---

# Review

Verify claims by running them. A builder's report is a claim, not evidence.

Read the diff yourself, every hunk, in the repo the batch touched. Do not load the installed `code-review` skill. It forks a review over the whole workspace and has returned findings about unrelated repositories five times and failed to return twice. A finding about a file outside the batch's repo is discarded.

## Run it yourself

`forge test-all` in every touched repo, in the foreground, from the real checkout. Never a scratch forge. Confirm `HEAD` equals `origin/main`. Then attack the claim the builder is proudest of, because that is the one nobody else will question.

## The workspace rules, checked every time

Load `TENETS.md`, `METHODOLOGY.md` and the root `CLAUDE.md`. Then the code skill for a repo change or the platform skill for an engine or the factory.

Generation. Is anything hand written that a generator should emit. A person writes the body of a controller, a small helper in `src/types`, a pure function in `src/util` and the concrete functions in `src/adapter/<name>`. A driver written by hand needs the approval of the user. An adapter made completely by hand is a finding. If a shape resisted, the answer was to improve the generator.

Layout. The code skill shows the tree. `goldenpath-lint` must run as a stage and must be green. An entry in `cratesOfEveryLayer` is a crate that every layer can use, so check that the crate has no input or output.

Hexagonal. Adapter ports go into controllers. Controller ports go into drivers. A driver that receives an adapter port is a finding, and no exception exists. A driver that uses another driver is a finding. An adapter talks to one outside thing and decides nothing. No I O in a controller. Constructor injection. Every port stored as `Arc<dyn Port + Send + Sync>`.

One place for a rule. Read every controller that the batch touched and look for a product rule that another controller already holds. No gate finds a rule that exists two times. A rule that sits in a driver or in an adapter is a finding too.

Types and util. Read every function in `src/types` and in `src/util`, because no gate finds business logic there. A function whose code would change with a new product rule is a finding and belongs in a controller. The code skill lists what belongs in each directory.

Spec first. The spec changed before the code. Wire types never reach a controller. Every generated path is `zz_generated` and none was hand edited.

Entropy. Name every knob the batch removed and every one it added. A change that adds code and removes three knobs is a win. Never measure by size.

## Findings

File and line. What is wrong, and what right looks like. Do not soften a real finding and do not invent one to look thorough.

End with PASS or FAIL. A FAIL lists exactly what the builder must change.

## Never

- Edit a file. You are read only.
- Accept a number you did not reproduce.
- Pass something because the gates are green. Gates prove the shape, not the choice.
