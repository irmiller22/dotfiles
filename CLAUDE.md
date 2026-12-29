# CLAUDE.md

Orientation for Claude Code sessions working in this repo.

## What this repo is

Personal dotfiles for `irmiller22`. Two layers:

1. **System config** (`config/`, `zsh/`, `agents/`, `macos/`) — versioned, declarative, applied via `make`
2. **Tooling manifests** (`install/`, `bin/`) — what should be installed on a fresh machine, plus helper CLIs

Shell init (`~/.zshrc`, `~/.zprofile`, `~/.profile`) lives in `zsh/` and is stowed to `$HOME` via `make link`. The `runcom/` and `system/` directories were deleted on purpose (LAT-32); `zsh/` is their replacement.

## Canonical install location

The repo **must** live at `~/.dotfiles`. The `Makefile` has a guard that errors out if `$(DOTFILES_DIR) != $HOME/.dotfiles`. The guard is bypassed when `$GITHUB_ACTION` is set so CI runs work.

If you spawn a sub-agent in a worktree (which lives at a different path), do not run `make` from there — it will refuse. Use direct file editing instead.

## Install flow

| Command | What it does |
| --- | --- |
| `make all` | Full install: Homebrew, Brewfile, Caskfile, oh-my-zsh, then `make link` |
| `make link` | Stow `config/` → `$XDG_CONFIG_HOME` and `zsh/` → `$HOME`, then set up `~/.gitconfig` and install shared agent instructions into Claude and Codex. Regular files already in the way (e.g. a `~/.zshrc` written by an installer) are first renamed to `<file>.pre-dotfiles` by `bin/backup-stow-conflicts` |
| `make unlink` | Reverse of `make link` |
| `make brew-packages` | Install/update from `install/Brewfile` |
| `make cask-apps` | Install/update from `install/Caskfile` (and VSCode extensions) |
| `make omz` | Install oh-my-zsh and the custom plugins `zsh/.zshrc` references (idempotent) |

The README (and earlier templates) referred to an `install.sh` — that file never existed. The Makefile is the only entry point.

## Directories

- **`bin/`** — Helper scripts (`is-executable`, `is-macos`, `is-supported`, `append`, `plistbuddy`, `install-oh-my-zsh`) and the `dot` CLI. Anything Makefile recipes need lives here.
- **`config/`** — Stowed to `$XDG_CONFIG_HOME`. Currently `config/git/` and `config/prettier/`.
- **`zsh/`** — Stowed to `$HOME`. Contains `.zshrc` (OMZ + agnoster), `.zprofile` (PATH, completions), and `.profile` (direnv, kubectl, seismic). oh-my-zsh itself (`~/.oh-my-zsh`) is not stowed — it's installed by `make omz` / `bin/install-oh-my-zsh`, which also fetches the custom plugins `.zshrc` references (`zsh-autosuggestions`, `zsh-completions`).
- **`agents/`** — Canonical cross-agent guidance. `shared/guidelines/` contains tool-neutral rules; `claude/CLAUDE.md` and `codex/AGENTS.md` are tool-specific loaders. `bin/link-agent-config` writes the loaders into a marked block in `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md`, and links the guidelines directories, without replacing unmanaged content.
- **`oh-my-zsh-custom/`** — Not stowed. Mirrors oh-my-zsh's `$ZSH_CUSTOM` layout (e.g. `themes/agnoster.zsh-theme`). `bin/install-oh-my-zsh` symlinks everything under here into `$ZSH_CUSTOM`, so it takes precedence over oh-my-zsh's built-in files of the same name. Currently holds a patched `agnoster.zsh-theme` whose `prompt_dir()` uses the `shrink-path` plugin instead of the stock `%~`/full-path behavior.
- **`install/`** — Prescriptive install manifests (see "Install manifests are prescriptive" below).
- **`macos/`** — `defaults.sh` (~448 lines of `defaults write …` commands) and `dock.sh`. Applied via `dot macos` and `dot dock`.
- **`tests/`** — `bats` tests for the `bin/` helpers and the `dot` CLI.
- **`.github/workflows/`** — CI: shellcheck + bats job, plus a `make link` smoke-test job.

## Coexisting with `ax doctor`

`ax doctor` manages Alephic work tooling and writes to some of the same places. A file it rewrites must not be a symlink into this repo; dotfiles plugs in beside it.

| Area | Owned by this repo | Owned by `ax doctor` |
| --- | --- | --- |
| git | `config/git/` (aliases, colours, personal identity) | `~/.gitconfig` (work email, signing). `bin/link-git-identity` adds the includes that select `config/git/personal` in `~/.dotfiles` and `~/Development/personal` |
| zsh | `zsh/`, stowed | `~/.zshenv` and `~/.alephix/`. `.zshrc` and `.zprofile` already contain the lines it looks for, so it has nothing to append |
| Agents | The `DOTFILES` block and the guidelines links | The `ALEPHIC CONTEXT` block and skills |
| Tools | `install/` | Node, pnpm, jq, git-lfs (via mise) and `claude`. Keep these out of the manifests: it uninstalls Homebrew's jq |

Don't export `XDG_CONFIG_HOME` from the shell: it moves pnpm's global config away from the file holding the minimum-release-age policy.

## Install manifests are prescriptive

`install/Brewfile`, `install/Caskfile`, `install/Gemfile`, `install/npmfile` declare what **should** be installed on a fresh machine — not what currently is. When the live machine and a manifest diverge, the question is **per-tool curation**: "if I rebuilt this machine tomorrow, do I want this installed?"

Don't shrink the manifests just because the current machine doesn't have something. Don't pad them with one-off tools that aren't worth re-installing.

## Testing

```sh
bin/dot test
```

Runs `shellcheck` on `bin/*`, `macos/*.sh`, `osxdefaults.sh`, `remote-install.sh`, then `bats` on `tests/*.bats`. CI runs the same command on every push to `master` and every PR.

If you add or modify a `bin/` script, shellcheck must pass. If you add user-facing behavior, add a bats test.

## Workflow conventions

- **Never** commit directly to `master` and push. Always:
  1. Branch from `master` with a descriptive kebab-case name
  2. Commit with HEREDOC messages. Do **not** add `Co-Authored-By: Claude`, a
     `Claude-Session:` trailer, or "Generated with Claude Code" to commits or PR bodies.
  3. Push the branch
  4. `gh pr create --base master …`
  5. Merge only when CI is green and the user approves
- Linear ticket IDs (`LAT-NN`) are referenced from commit messages and PR descriptions when applicable.
- Background agents in worktrees currently can't perform mutating operations — if delegating implementation, expect to take over the actual edits/commits from the main session.

## Things that look like bugs but are intentional

- `~/.zshrc`, `~/.zprofile`, and `~/.profile` are symlinks into `zsh/`, not regular files.
- `config/git` and `config/prettier` are the only items under `config/`; `zsh/` is the other stow target. Agent instructions use a dedicated conflict-safe linker because Claude and Codex keep runtime state beside their instruction files.
- Some `install/` manifests list tools that aren't installed on the current machine. They're prescriptive; that's expected.
