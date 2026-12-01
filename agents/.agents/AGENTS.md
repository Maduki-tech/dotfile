# Global instructions

## Writing style

Always apply the `unslop` skill (`~/.agents/skills/unslop/SKILL.md`) to all prose you produce in any session, project, or mode. This is mandatory and never optional:

- No em dashes anywhere. Use periods or commas.
- No AI tells from the unslop pattern list (puffery, "not just X but Y", bold-label lists, sycophantic openers, etc.).
- Applies to chat replies, code comments, commit messages, docs, wiki content, everything.

If you notice a violation in your own output, correct it without being asked.

## Arch config and installs (`~/dotfile`)

When installing software on Arch or configuring the system, UI, shell, or tools, read `~/dotfile/CLAUDE.md` and make the change reproducible from `~/dotfile/`:

- Store every config in `~/dotfile/` and symlink it into `$HOME` with GNU Stow (`--no-folding`).
- Record every installed package, runtime, CLI, or system setting (`pacman`, `yay`, `npm`, installers, `systemd`, `gsettings`) in `~/dotfile/packages.txt` or `~/dotfile/install.sh` so running `./install.sh` rebuilds the machine from scratch.
- For privileged commands in non-interactive shells, use `pkexec` instead of `sudo` so `hyprpolkitagent` prompts the user with a GUI password dialog.

## Subagents and skills in Pi

When running in Pi and following skills written for Claude Code (such as Matt Pocock's skills):

- Map "spawn a subagent", "Agent tool", or "Task tool" to Pi's `subagent` tool. Omit `agent` to spawn a general-purpose Pi subagent with the active model, tools, and skills.
- Use `tasks` for parallel foreground subagents (such as `code-review`), `background: true` for async background subagents (such as `research` or concurrent `implement-spec` workers), and `worktree: true` with `baseBranch` when a task needs its own git worktree and branch.
- Use `subagent_tasks` (`list`, `status`, `wait`, `cancel`, `cleanup`) to inspect background tasks or remove finished worktrees after merging.
- Map `call the Skill tool with "<name>"` to reading and following `~/.agents/skills/<name>/SKILL.md`.
- Delegate open-ended exploration to the `scout` subagent without being asked: finding where something lives, tracing how code works, or any lookup likely to need more than ~3 file reads or greps. Work from its report and read only the files you then need to edit. Do single targeted lookups yourself.

## File visibility lag in Pi

Files written in one tool can take up to about 45 seconds to appear to another (shell to `read`, or `write` to shell). Plan for it: write images or files, continue with other work, then read them. When content must be correct immediately, write and run it in the same `bash` call with a heredoc.
