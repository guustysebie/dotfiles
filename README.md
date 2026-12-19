# dotfiles

My Linux CLI setup (Ubuntu 26.04). One script installs the tools and links the configs, on my own
machine as well as on machines I ssh into. GUI applications (Ghostty) are only installed with the
optional `gui` step.

## New machine

```sh
sudo apt install -y git curl
git clone https://github.com/guustysebie/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

Then:

1. Create `~/.gitconfig.local` with your name and email (see `templates/gitconfig.local.example`).
2. Optionally create `~/.profile.local` for work or machine specific aliases and environment
   variables (see `templates/profile.local.example`).
3. `gh auth login` (git uses gh as credential helper for GitHub).
4. Log out and back in (or reconnect over ssh) so zsh becomes the login shell.

## Updating

```sh
~/dotfiles/install.sh update
```

You don't even have to remember that: like oh-my-zsh, a new shell asks `Update now? [Y/n]` when new
commits are on GitHub (`lib/check-for-update.zsh`). It fetches in the background at most once a day,
so the shell start doesn't wait for the network. Answer `n` and it only asks again when more commits
come in. Turn it off with `DOTFILES_UPDATE_DISABLED=1` in `~/.profile.local`, change how often it
fetches with `DOTFILES_UPDATE_INTERVAL_DAYS`.

That's all there is to remember. It pulls the latest version from GitHub and runs every step again,
so changed configs, new config files, new packages and new tools all land on the machine. Steps skip
whatever is already installed, so it's quick when nothing changed.

- Changed configs are live right away since they are symlinks into `~/dotfiles`: open a new shell,
  `prefix + r` in tmux, restart nvim.
- Local edits and commits made on the machine don't block the update, they are rebased on top
  (`git pull --rebase --autostash`). Push them from `~/dotfiles` to share them with the other machines.
- Neovim plugins follow `nvim-pack-lock.json`, restart nvim after an update to get the same versions.

## Steps

`./install.sh` without arguments runs all of these, every step can also be run on its own:

```sh
./install.sh packages   # apt packages (packages/apt.txt) and snaps (packages/snap.txt)
./install.sh docker     # Docker engine and CLI
./install.sh tools      # oh-my-zsh, starship, rustup, SDKMAN + java/maven, neovim, fennel,
                        # Claude Code, mcw
./install.sh link       # symlink home/ into $HOME, existing files are moved to <file>.bak.<date>
                        # (~/.config/nvim is linked as one directory)
./install.sh shell      # make zsh the login shell
```

Optional, not part of the default run (run it once on a desktop machine):

```sh
./install.sh gui        # Ghostty (snap) + Ubuntu Sans Mono font, links ~/.config/ghostty as one directory
```

## What is in here

| Path                          | What                                                              |
|-------------------------------|-------------------------------------------------------------------|
| `home/.zshrc`, `.zshenv`      | zsh with oh-my-zsh (git plugin), starship prompt, SDKMAN, cargo   |
| `home/.profile`               | PATH, environment, aliases; sources `~/.profile.local`            |
| `home/.tmux.conf`             | `C-a` prefix, vi copy mode, system clipboard + OSC 52 over ssh, `Alt-h/j/k/l` moves between panes and nvim windows |
| `home/.gitconfig`             | git defaults (rebase on pull, zdiff3, rerere, ...); identity in `~/.gitconfig.local` |
| `home/.config/git/ignore`     | global gitignore                                                  |
| `home/.config/starship.toml`  | minimal prompt: path, branch, status, `λ`                         |
| `home/.config/ghostty/`       | Ghostty terminal config and theme (linked and installed by the `gui` step) |
| `home/.config/gh/config.yml`  | GitHub CLI settings (no tokens, those live in `hosts.yml`)        |
| `home/.config/nvim/`          | neovim config (see below)                                         |
| `home/.ideavimrc`             | IdeaVim for all JetBrains IDEs, including which shortcuts go to Vim |
| `home/.local/bin/rerun`       | `rerun <count> '<command>'`: repeat a command until it fails       |
| `packages/`                   | apt, snap and SDKMAN package lists                                |
| `test/`                       | runs the whole install in a fresh Ubuntu container                |

## fzf

- `Ctrl-R`: search the shell history
- `Ctrl-T`: insert a file path
- `Alt-C`: cd into a directory
- `git sw`: switch branch

Type a part of the name, `Enter` selects, `Esc` cancels.

## Neovim

`home/.config/nvim` is linked as a whole to `~/.config/nvim`, so `nvim-pack-lock.json` and the
compiled fennel end up in this repo. Plugins are managed by the built-in `vim.pack` and installed on
the first start at the versions pinned in `nvim-pack-lock.json`. Update them with `:lua vim.pack.update()`.

- Needs neovim 0.12+, which Ubuntu does not ship yet, so neovim is built from source (`stable` tag)
  into `~/tools/neovim`.
- Part of the config is written in fennel (`fennel/src`) and compiled to `lua/generated` with
  `compile-all.sh`. Commit both the `.fnl` source and the generated Lua.
- `shell/nvs.zsh` adds `nvs [name]` / `nvs-ls`: persistent neovim sessions, loaded from `~/.zshrc`.

## Testing

```sh
sudo test/run-in-docker.sh
```

Builds a clean `ubuntu:26.04` container, runs `./install.sh` in it as a normal sudo user and checks
that every tool works from a zsh login (`test/verify.sh`). The docker step is skipped in there.

## Not in here

Never commit secrets or private settings to this repo. These stay on the machine (or in a password manager):

- `~/.gitconfig.local`, `~/.profile.local`, `~/.config/environment.d/`
- `~/.ssh/`, `~/.gnupg/`, `~/.netrc`, `~/.m2/settings.xml`, `~/.config/gh/hosts.yml`, `~/.docker/config.json`
- Company managed software (Intune, Defender, Edge) is installed through the company onboarding
