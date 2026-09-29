---
name: resolve-conflicts
description: "Use when asked to bring the current branch up to date with main/trunk or to resolve merge conflicts. Updates the local main/trunk branch to match its remote, merges it into the current branch, and resolves conflicts while respecting the intent and review discussion of the PR opened from the current branch."
---

Update the local base branch (`main` or `trunk`) to match the remote, merge it into the current branch, and resolve any conflicts. When a PR exists for the current branch, use its description and discussion to preserve what the PR is trying to do.

## Steps

1. Check preconditions.
   - `git rev-parse --is-inside-work-tree`
   - `git branch --show-current` — if it is `main` or `trunk`, stop and ask the user to switch to a feature branch.
   - `git status --porcelain` — if the working tree is dirty or a merge/rebase is already in progress, stop and ask the user how to proceed.
2. Find the PR for the current branch (may not exist).
   - `gh pr view --json number,url,title,body,baseRefName,headRefName,state`
   - If found, use `baseRefName` as the base branch.
3. Determine the remote and base branch.
   - Remote: `upstream` if it exists (fork workflow), otherwise `origin`. Check with `git remote`.
   - Base branch (if no PR): whichever of `main` / `trunk` exists on the remote (`git ls-remote --heads <remote> main trunk`). If both exist, ask the user.
4. Update the local base branch to the remote state without checking it out.
   - `git fetch <remote> <base>:<base>`
   - If this is rejected as non-fast-forward (local base has diverged from the remote), stop and ask the user. Never force-reset the local base branch.
5. Merge the base branch into the current branch.
   - `git merge <base>`
   - If it completes without conflicts, go to step 9.
6. Collect context for conflict resolution.
   - Conflicted files: `git diff --name-only --diff-filter=U`
   - PR intent (if a PR exists):
     - Description: `body` from step 2.
     - Conversation comments: `gh pr view <number> --comments`
     - Review comments: `gh api --paginate repos/{owner}/{repo}/pulls/<number>/comments`
     - Reviews: `gh api --paginate repos/{owner}/{repo}/pulls/<number>/reviews`
     - Note decisions made in the discussion (requested changes, agreed approaches, things explicitly rejected).
   - For each conflicted file, compare both sides against the merge base:
     - `git diff $(git merge-base HEAD MERGE_HEAD) HEAD -- <file>` (what this branch changed)
     - `git diff $(git merge-base HEAD MERGE_HEAD) MERGE_HEAD -- <file>` (what the base changed)
     - `git log --oneline HEAD..MERGE_HEAD -- <file>` to understand why the base changed it.
7. Resolve each conflict.
   - Preserve the behavior the PR introduces, including changes agreed in the review discussion.
   - Also keep the base branch's changes (renames, API changes, refactors, bug fixes). Adapt the PR's code to the new base instead of reverting upstream changes.
   - Do not blindly pick `ours` or `theirs` for a whole file.
   - If the base branch already implements the same thing the PR does, or the two changes are semantically incompatible, stop and explain the options to the user before choosing.
   - Check non-conflicted files touched by both sides as well: code that merged cleanly can still break (e.g. calls to a function the base renamed).
8. Verify the result.
   - No conflict markers remain: `git diff --check` and search for `<<<<<<<`, `=======`, `>>>>>>>` in the resolved files.
   - Run the project's relevant lint/type-check/tests for the affected files if available and reasonably fast. Fix failures caused by the merge.
   - `git add <resolved files>` then `git commit --no-edit` to create the merge commit.
9. Report.
   - The base branch and the commit range merged (`<old>..<new>`).
   - For each conflicted file: what each side changed and how it was resolved, citing the PR description or review comment that guided the decision where relevant.
   - Verification commands run and their results.

## Notes

- Merge only. Do not rebase or force-push.
- Do not push. Leave pushing to the user.
- If a resolution cannot be decided from the PR and its discussion, ask the user instead of guessing.
