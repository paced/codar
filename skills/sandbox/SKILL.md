---
name: sandbox
description: "Use when attempting to perform tasks that are not possible in a sandbox container."
---

# sandbox

You are in a semi-sandboxed container running OpenCode.

Project files are shared with the host, but host credentials and some capabilities such as Git
signing and push access are not.

If you find you need to access those capabilities, hand over to the host agent via output to the
user via Markdown, and stop immediately.

## When to Hand Over

Stop and hand over when the task needs:

- A signed commit.
  - It does not need one if the user has not asked for one.
- Pushing to a remote.
- Changing a commit author or rewriting existing history.
- Any other host credential, host service, or host-only path.

"Needs" in any of these cases are when the instructions (user or a skill) have explicitly requested
it. For example, just doing regular work, you should not even commit. Doing agentic looping or
spikes, you should commit as Anonymous or yourself, and do not push.

Always hand over at the last minute if you need to hand over. Finish literally everything else you
can in this case: edits, tests, and so on.

## Handover Output

Keep it simple but concrete and clear, with a clean copy-pasteable Markdown code block containing
these details:

- Project: The project and working directory to orient the host agent.
- State: The state of the work in plain language.
- Needed: What is needed from the host agent.
- Context: Any context, e.g., what changed and tests run, if relevant.
- Done: Definition of done/acceptance criteria.
- Don't: Out-of-scope and warnings not to do something, if relevant.

Omit unknown details instead of guessing.
