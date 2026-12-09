# dotfiles

My Linux setup (Ubuntu 26.04, GNOME). One script installs the tools and links the configs.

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
4. Log out and back in so zsh becomes the login shell.

Every step can be run on its own and rerun safely:

```sh
./install.sh packages   # apt packages (packages/apt.txt) and snaps (packages/snap.txt)
./install.sh apps       # Chrome, 1Password, Zoom, Slack, Docker
./install.sh tools      # oh-my-zsh, starship, rustup, SDKMAN + java/maven, neovim, fennel,
                        # Claude Code, JetBrains Toolbox, mcw, Hack Nerd Font
./install.sh link       # symlink home/ into $HOME, existing files are moved to <file>.bak.<date>
                        # (~/.config/nvim is linked as one directory)
./install.sh gnome      # GNOME settings (gnome/settings.ini)
./install.sh shell      # make zsh the login shell
```

## What is in here

| Path                          | What                                                              |
|-------------------------------|-------------------------------------------------------------------|
| `home/.zshrc`, `.zshenv`      | zsh with oh-my-zsh (git plugin), starship prompt, SDKMAN, cargo   |
| `home/.profile`               | PATH, environment, aliases; sources `~/.profile.local`            |
| `home/.tmux.conf`             | `C-a` prefix, vi copy mode, system clipboard + OSC 52 over ssh     |
| `home/.gitconfig`             | git defaults (rebase on pull, zdiff3, rerere, ...); identity in `~/.gitconfig.local` |
| `home/.config/git/ignore`     | global gitignore                                                  |
| `home/.config/starship.toml`  | minimal prompt: path, branch, status, `λ`                         |
| `home/.config/ghostty/`       | Ghostty terminal config and theme                                 |
| `home/.config/gh/config.yml`  | GitHub CLI settings (no tokens, those live in `hosts.yml`)        |
| `home/.config/nvim/`          | neovim config (see below)                                         |
| `home/.ideavimrc`             | IdeaVim for all JetBrains IDEs, including which shortcuts go to Vim |
| `home/.local/bin/rerun`       | `rerun <count> '<command>'`: repeat a command until it fails       |
| `gnome/settings.ini`          | dark theme, `Ctrl+Alt+N` opens nvim, tiling assistant colours     |
| `packages/`                   | apt, snap and SDKMAN package lists                                |

## Neovim

`home/.config/nvim` is linked as a whole to `~/.config/nvim`, so `nvim-pack-lock.json` and the
compiled fennel end up in this repo. Plugins are managed by the built-in `vim.pack` and installed on
the first start at the versions pinned in `nvim-pack-lock.json`. Update them with `:lua vim.pack.update()`.

- Needs neovim 0.12+, which Ubuntu does not ship yet, so neovim is built from source (`stable` tag)
  into `~/tools/neovim`.
- Part of the config is written in fennel (`fennel/src`) and compiled to `lua/generated` with
  `compile-all.sh`. Commit both the `.fnl` source and the generated Lua.
- `shell/nvs.zsh` adds `nvs [name]` / `nvs-ls`: persistent neovim sessions, loaded from `~/.zshrc`.

## Not in here

Never commit secrets or private settings to this repo. These stay on the machine (or in a password manager):

- `~/.gitconfig.local`, `~/.profile.local`, `~/.config/environment.d/`
- `~/.ssh/`, `~/.gnupg/`, `~/.netrc`, `~/.m2/settings.xml`, `~/.config/gh/hosts.yml`, `~/.docker/config.json`
- Company managed software (Intune, Defender, Edge) is installed through the company onboarding
