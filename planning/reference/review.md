# Code review

For a code review report, such as one saved under a plan's `reviews/`, which `plan-lint` checks. The goal is to catch, before a human or a bot does, the issues automated PR reviewers such as Copilot and Linear raise, and then to remove each finding's whole class.

## Passes

1. **Tools.** Run the commands under `## Gates` in `PLAN.md`, the repo's linters and the type checker. Report their failures as findings, and spend no review time on what they already catch.
2. **Bug hunt.** For each hunk in `git diff <base>` (the commit the change started from), plus each new file from `git status --short`, run the checklist below.
3. **Spec and standards.**
   - **Spec:** every requirement of the sub-plan is met, and nothing outside its scope was added.
   - **Standards:** the rules in the project's standards files for the domains the diff touches, citing rule ids where the project uses them.
   - **Suppressions:** any new suppression or lint disable is a finding, unless the project's policy allows it with a reason.
   - **Deletions:** ask of each hunk whether the sub-plan would still be done without it.
4. **Recurring findings.** Check every item in the project's review-history file (project notes, "Review history").
5. **Verify each candidate.** Keep a finding only when you can state a concrete failure: this input or state produces this wrong result. Trace it through the code, or prove it with a scratch test you delete afterwards. Drop anything speculative.

## Checklist

- **Absence:** a null or undefined dereference; an unchecked optional, map lookup or array index.
- **Boundaries:** off-by-one; empty, single, huge, duplicate, Unicode and whitespace inputs.
- **Logic:** inverted or incomplete conditions, the wrong operator, unreachable branches, a fallthrough.
- **Async and errors:** a missing `await`; an unhandled promise; a swallowed or over-broad catch; an error that loses its cause; cleanup skipped on the error path.
- **Resources:** files, connections, timers or listeners left open.
- **State:** a mutated input or shared object; check-then-act races; a non-atomic update.
- **Ordering:** relying on filesystem listing, map iteration or object key order without sorting.
- **Parsing:** regex anchors, escaping or greediness; number parsing; path separators; relative versus absolute paths; time zones.
- **Security:**
  - injection (shell, SQL, path traversal);
  - unvalidated external input;
  - secrets in code or logs;
  - unsafe deserialization;
  - overly broad permissions.
- **Contracts:** an exported API or return type changed; a docstring, comment or message that no longer matches the behavior; a misleading name.
- **Performance:** repeated work inside loops; N+1 calls; unbounded memory; blocking I/O on a hot path.
- **Maintainability:** dead code; unused imports or variables; duplicated logic; magic values; typos in identifiers, messages and docs.
- **Tests:**
  - a changed branch with no test;
  - an assertion that cannot fail;
  - a test that depends on order, time, network or the machine;
  - test or build config that hides failures.
- **Dependencies:** a new or changed dependency or lockfile entry that the sub-plan doesn't need.

## Finding format

```markdown
### R-NN · bug | risk | nit · <checklist item>
**Where:** `path:Lstart-end`
> the exact code lines
**Failure:** <input or state> → <wrong result>
**Fix:** one line.
```

A finding that cites a rule adds a second citation, with the rule's quoted lines. The review ends with one line: `approve`, `changes needed` or `blocked: <reason>`. Leave out praise, and don't restate the diff. Run `plan-lint file <review> <root>` before reporting.

## Closing the loop

When the same checklist item turns up in two sub-plans, or in a finding from an outside reviewer (a bot or a person) after merge, add a one-line entry to the project's review-history file. Write it as the input or pattern to look for, plus one example citation. Later reviews check it in pass 4.
