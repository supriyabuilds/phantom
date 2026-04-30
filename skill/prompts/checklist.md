# Pre-merge checklist

Run this checklist after the reviewers have reached consensus and before declaring the work mergeable. The orchestrator runs this against the change directly. Do not dispatch the checklist to the reviewers.

The checklist exists because reviewer consensus is necessary but not sufficient. The reviewers catch issues inside the change. The checklist catches drift between the change and the surrounding project.

Answer each of the four questions with a `pass` or `fail` and a one-line justification. If any question fails, the work goes back as `needs-revision` even though the reviewers approved.

## 1. Coding principles

Does the change respect the existing patterns in this project? Look at:

- The shape of similar functions or modules already in the codebase
- Naming conventions, file organization, error handling style
- Anything called out in `CONVENTIONS.md`, `CONTRIBUTING.md`, or a similar document

A change can be technically correct and still violate the project's conventions. The question is not "is this code good" — it is "does this code belong here, in this project, alongside what is already here."

`pass` if the change looks like it was written by someone who has read the rest of the codebase. `fail` if it imports a foreign style without justification.

## 2. Architecture drift

Does the change stay inside the current architecture, or does it quietly introduce a new pattern that does not belong here?

Examples of drift:

- Adding a new layer of abstraction the project does not currently use
- Calling a service directly when other code goes through a facade
- Introducing a new dependency for something that could be done with an existing one
- Splitting responsibility across modules in a way that does not match the rest of the project

Drift is harder to spot than principle violations because the change in isolation often looks fine. The question is whether it fits with everything else.

`pass` if a future reader of the codebase would not be surprised by this change. `fail` if it reads as the start of a new pattern that nothing else in the project follows.

## 3. Tests

Do the tests genuinely verify the new behavior, or do they just pass?

The two failure modes here:

- **Tests that pass without testing**: assertions that would still hold if the implementation were stubbed out, snapshot tests that capture the bug instead of catching it, mocks that bypass the actual logic.
- **Tests that test implementation, not behavior**: tests that will break on the next refactor even though the behavior is unchanged.

For bug fixes specifically: is there a regression test that would have caught the original bug? If not, the fix is not done.

`pass` if removing the implementation would cause the tests to fail in a meaningful way. `fail` if the tests are decorative.

## 4. Reviewer convergence

Did all three reviewers actually agree, or did one give a soft `approve` while flagging concerns in `non_blocking_notes`?

A unanimous `approve` is not always strong consensus. Look at:

- Confidence levels — was anyone `low` confidence?
- Non-blocking notes — did any reviewer flag something they almost made blocking?
- Whether the reviewers converged on the same reading of the change, or whether they each approved for different and partially incompatible reasons

`pass` if the three reviewers read the change the same way and approved with confidence. `fail` if the consensus is technical but soft.

## Returning the result

Return a structured summary:

```json
{
  "checklist": {
    "coding_principles": { "result": "pass" | "fail", "justification": "one line" },
    "architecture_drift": { "result": "pass" | "fail", "justification": "one line" },
    "tests": { "result": "pass" | "fail", "justification": "one line" },
    "reviewer_convergence": { "result": "pass" | "fail", "justification": "one line" }
  },
  "overall": "pass" | "needs-revision"
}
```

`overall` is `pass` only if all four checks pass. Otherwise it is `needs-revision`, regardless of the reviewer consensus.

The user can still choose to override a `needs-revision` result. The override is logged. The point of the checklist is to make sure the user is making the call with full information, not to block them from making it.
