# GitHub Issues

Track HearthHelp issues and specs in [achvanov7/HearthHelp](https://github.com/achvanov7/HearthHelp/issues). Use the GitHub connector or the GitHub CLI (`gh`).

Before posting, verify the target repository with the connector or `gh repo view --json nameWithOwner`. In a fork, check the intended destination with the user if it differs from `achvanov7/HearthHelp`.

This tracker is public. Keep game logs, player names, account identifiers and local deck names private. Use synthetic examples to describe a mulligan.

## Working with tickets

- To publish a spec or ticket, create a GitHub issue. To fetch one, read its body, labels, state and comments.
- To triage, list open issues and use the [triage labels](triage-labels.md). When the state changes, replace the previous triage label and preserve unrelated labels.
- Link implementation tickets to the spec as sub-issues. If unavailable, start each ticket with `Part of #<parent>` and list the tickets in the spec.
- Record prerequisites with GitHub’s **blocked by** relationship. If unavailable, add a line such as `Blocked by: #12, #13` to the dependent ticket. Work can start once all blockers are closed.
- Comment with the outcome before closing an issue.

## Pull requests

**PRs as a request surface: no.**

Keep pull requests out of the issue triage queue. Check whether a bare number refers to an issue or a pull request before acting.

## Wayfinding

Use one `wayfinder:map` issue per effort. Track each question or task as a child issue with the corresponding `wayfinder:research`, `wayfinder:prototype`, `wayfinder:grilling` or `wayfinder:task` label.

Choose the first open, unassigned child in map order with no open blockers. Assign it to the developer driving the work. When resolved, comment with the answer, close the child and link the result under **Decisions so far** in the map.
