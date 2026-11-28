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
