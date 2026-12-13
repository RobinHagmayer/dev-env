---
name: scoped-commits
description: Writes git commit messages in the Scoped Commits format, `scope: description`, where the scope is the area of code changed rather than a change type like feat or fix. Use when writing a commit message, committing, amending, squashing, or rewording commits, or writing a PR title that becomes a squash-merge commit, unless the repo already documents or uses a different convention.
---

Scoped Commits is a loose standard for commit messages: the **scope** — the subsystem, area, or module the commit touches — leads the subject line, because that is what everyone reading a log is scanning for.

```
<scope>: <description>

[optional body]

[optional trailer(s)]
```

Only the scope and description are required. Reverts, merges, and other special commits are exempt (see _Special commits_).

This is the default for repos without a convention of their own. If the repo's docs or recent log follow a different format — Conventional Commits (`feat(auth): …`), ticket-first subjects, or anything else consistent — write in that format and ignore the rest of this file.

## Scope names an area, not a category

`feat`, `fix`, `chore`, `refactor` classify the _kind_ of change and tell a reader nothing about where to look — that is Conventional Commits, a different standard. Under Scoped Commits the leading word is always the part of the system that changed, and the kind of change is left to the description's verb.

The two formats look similar enough to blend by accident. `fix(auth): login bug` is Conventional Commits; the Scoped Commits line for the same change is `auth: fix login bug`.

Real subject lines from projects that work this way:

| Project | Subject |
|---|---|
| Linux | `i2c: virtio: mark device ready before registering the adapter` |
| FreeBSD | `linuxulator: Return EINVAL for invalid inotify flags` |
| Git | `gitlab-ci: update macOS image` |
| Go | `net/http/cookiejar: add godoc links` |
| nixpkgs | `xwayland: 24.1.11 -> 24.1.12` |

## Process

### 1. Read the change

`git diff --staged` (or the range being reworded). The subject line is a claim about what the diff does — make it from the diff, not from the conversation that led to it, which usually describes intent rather than what landed.

Done when you can name every area the commit touches and say why it changed.

### 2. Learn the project's conventions

Scopes are per-project, and the value of the format comes from a log where the same area always carries the same word. Look in this order:

1. Documented rules — `CONTRIBUTING.md`, `docs/`, `.gitmessage`, a commit template, a commitlint config. Projects using Scoped Commits often pin the valid scopes and the description style there. A documented rule wins over everything below.
2. The scope already used for these files — `git log --no-merges --format='%s' -n 20 -- <changed paths>`.
3. The repo-wide vocabulary — `git log --no-merges --format='%s' -n 100`. The text before the first colon is the scope set the project actually uses.

If either source shows a different convention, follow it (see the top of this file).

Done when you can quote either a documented rule or prior subject lines using the scope you are about to write — or say plainly that the project has no convention yet and you are setting one.

### 3. Name the scope

The scope answers _where_, so reach for the name the project's contributors use for that area:

- a module or directory path — `net/http/cookiejar`, `parser`
- a component or feature area — `auth`, `billing`
- an infrastructure or build area — `gitlab-ci`, `docs`, `deps`

Reuse an existing scope verbatim when one fits. `auth` and `authentication` as two spellings of one area split the log into two piles that no grep finds at once.

Nested scopes narrow the area (`i2c: virtio:`) when the project already writes them that way.

When the change spans several areas, take the first of these that works:

1. A more general scope that covers all of them.
2. The scopes separated by commas.
3. `treewide`, `all`, or `global` if it touches the whole tree.
4. Failing those, treat it as a special commit: drop the scope and write a very good description.

### 4. Write the description

A short summary of what the change does, in the mood and capitalization the project's log already uses (imperative and lowercase is the common default — `add`, `fix`, `mark`). Aim for a subject line, scope included, under ~72 characters.

Make it specific enough to be recognized on its own: `auth: fix login bug` earns its place in a log scan; `auth: fix bug` does not.

### 5. Add a body when the diff leaves a question open

Blank line, then prose wrapped at ~72 characters. The body carries what the diff cannot show: why the change was needed, the approach and what was rejected, consequences for callers, the reproduction a fix closes. Skip it when the subject line already says everything — a version bump needs no body.

### 6. Add trailers when the project uses them

Blank line, then `Key: value` lines — `Jira-Ticket: PROJ-123`, `Signed-off-by:`, `Co-Authored-By:`. Follow whatever step 2 turned up. Attribution trailers your tool adds on its own are fine in addition to the project's.

A ticket number goes either in parentheses after the scope or in a trailer; match the project:

```
auth (PROJ-123): fix login bug
```

```
auth: fix login bug

Jira-Ticket: PROJ-123
```

## Committing

If asked only for a message, show it and stop. When asked to commit, check `git status` first.

- If changes are staged, respect that selection. Don't add unstaged work unless asked.
- If nothing is staged, review the diff and any new files. Stage only the files or hunks that clearly belong to the current task, then review `git diff --staged` and commit without asking again.
- Leave unrelated work untouched. If the intended scope is unclear or the index mixes unrelated changes, ask before proceeding.

Pass multi-line messages with `git commit -F -` and a heredoc so the body and trailers keep their line breaks. Amending, squashing, or rewording a commit that is already pushed needs a force-push, so confirm with the user first.

## Special commits

Reverts, merges, and the like take any format. Git's own default revert message is fine; so is a custom one that carries the original commit's scope. Some projects pin a format for these too — step 2 finds it.

## Not a changelog

A commit log is written for contributors tracking how the code got here; a changelog is written for users tracking what changed between releases. Write commit messages for the log, and write the changelog separately.
