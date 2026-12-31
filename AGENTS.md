# AGENTS.md

This file contains working rules for coding agents. Project facts and design decisions belong in `CONTEXT.md`, target architecture belongs in `ARCHITECTURE.md`, and temporary patches or upstream workarounds belong in `MAINTENANCE.md`.

## Documentation and comments

- Write new and revised English documentation in English, with a Simplified Chinese translation in `<filename>.zh.md` for every document other than `AGENTS.md` and `CONTEXT.md`.
- Do not add translations for `AGENTS.md` or `CONTEXT.md`.
- Keep project facts, module structure, and design decisions in `CONTEXT.md`. Keep this file limited to rules.
- **DO NOT WRAP LINES.** In Markdown, GitHub issues, pull requests and discussions, keep each prose paragraph on one source line. Let the frontend wrap text for display. Preserve meaningful breaks between paragraphs, list items and lines of code.
- Use the repository's `.markdownlint.json`. It disables the line length limit and checks for duplicate headings only among siblings.
- Write comments in Nix code in English.
- Unless stated otherwise, `.` means the directory containing the file. Do not use `./` in comments to mean the repository root. Shell commands inside code blocks may still use `./`.
- Minimize dashes in comments and prose. Use commas, colons, or separate sentences when possible. When a dash is necessary, use the ASCII hyphen `-`. Do not use em dashes, en dashes, or `--` in prose.
- These punctuation rules apply to comments and documentation text. Preserve generated content, command-line arguments, code snippets, paths, filenames, and upstream patch text as written.

## Workflow

1. **Edit configuration files directly.** Do not modify runtime state to implement a configuration change.
2. **Leave commits and pushes to the user.** Never run `git commit`, `git push`, `git reset --hard`, `git rebase`, `git checkout -- <file>`, forced pushes, or history rewrites. Read-only git commands such as `git status`, `git diff`, `git log`, and `git show` are allowed. Automatically stage files changed by the current task after editing, including new files, deletions, and both sides of renames, so Git flakes can see the changes during subsequent Nix operations. Also automatically stage user changes discovered while working, including unrelated modified or untracked files and both sides of renames. Inspect existing changes before staging, preserve their contents, and report which user changes were staged. After a change, provide a concise change list. If the worktree was clean before the change, provide a draft commit message for the user to review. Otherwise, distinguish staged from unstaged changes and do not draft a message covering only the work just completed. When the worktree already contains extensive changes, prefer either omitting the draft commit message or drafting one for all uncommitted changes. Before drafting a message for all uncommitted changes, inspect the staged and unstaged changes and untracked files, and state the message's scope explicitly.
3. **Leave system switches to the user.** Never run `sudo nixos-rebuild switch`. It can terminate running applications. The user runs the rebuild and confirms its output. Safe checks such as `nix eval`, `nix build`, and `nix flake check` are allowed when they do not activate a new system.
4. **Write commit messages in English using [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/).** Use a prefix such as `fix:`, `feat:` or `refactor:`. **DO NOT WRAP LINES.** Prefer a short subject alone. If a body adds necessary context, separate it from the subject with a blank line and keep each paragraph on one source line. Summarize the change without repeating code or documentation. Apply these rules to drafts for user review. Do not add `Co-Authored-By` or similar trailers.
5. **Prefer declarative configuration for appearance and behavior.** Change Nix modules and let the user rebuild. Do not use graphical settings, IPC commands, or handwritten edits under `~/.local/state/` to change current state. Runtime files may be read for verification.
6. **Respect user-controlled actions.** Installations, removals, desktop switches, system activation, commits, and pushes require explicit user authorization. Safe read-only inspection is allowed.
7. **Load optional and application modules through the helper.** Do not import modules under `modules/optional/` or `apps/` directly. Import them through `utils/optional_import.nix` so missing paths are skipped with a warning.
8. **Regenerate affected flakes after input or metadata changes.** From the repository root, run `nix run .#write-flake` for x86_64 and `nix run '.?dir=platforms/aarch64-linux#write-flake'` for ARM. Regenerate both after shared changes. Inspect and stage each generated `flake.nix`. Do not edit generated headers or literal inputs by hand. Keep lock updates scoped to the intended entry.
9. **Show the full commit message when reporting a commit to the user.** Read the recorded message with `git show -s --format=%B <commit>` and display it verbatim in a code block, including the subject, body, and any trailers. Preserve line breaks and blank lines. Never substitute a summary or the subject alone for the full message.

## Protected files

- Do not modify `modules/home/mooling/README.md` unless the user explicitly requests it.

## Maintenance records

- Update `CONTEXT.md` when repository facts, module ownership, or design decisions change.
- Update `MAINTENANCE.md` for every temporary workaround, source patch, alternative package source, or configuration exception. Record the reason, upstream evidence or link, removal condition, and verification command.
- Check `MAINTENANCE.md` before updating `flake.lock`, dependencies, overlays, or package overrides. Remove or archive obsolete entries when upstream fixes make them unnecessary.
