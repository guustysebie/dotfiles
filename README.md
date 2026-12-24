# dotfiles

My Linux CLI setup (Ubuntu 26.04). One script installs the tools and links the configs, on my own
machine as well as on machines I ssh into. The desktop (sway) and GUI applications (Ghostty) are only
installed with the optional `gui` step.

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
./install.sh packages   # apt packages (packages/apt.txt)
./install.sh docker     # Docker engine and CLI
./install.sh tools      # oh-my-zsh, starship, rustup, SDKMAN + java/maven, neovim, fennel,
                        # Claude Code, mcw, scc
./install.sh link       # symlink home/ into $HOME, existing files are moved to <file>.bak.<date>
                        # (~/.config/nvim is linked as one directory)
./install.sh shell      # make zsh the login shell
./install.sh sshd       # sshd setting for rview (only on machines with an ssh server, needs sudo)
```

Optional, not part of the default run (run it once on a desktop machine):

```sh
./install.sh gui        # sway desktop (packages/gui.txt), Ghostty (built from source on 26.04+, PPA on
                        # 24.04), Ubuntu Sans Mono font;
                        # links ~/.config/{sway,i3status,fuzzel,mako,ghostty,xdg-desktop-portal};
                        # starts the rview listener and includes its ssh config in ~/.ssh/config
./install-ghostty.sh    # only build Ghostty from the signed release tarball into ~/.local
                        # (./install-ghostty.sh 1.4.1 for an other version)
```

## Desktop (sway)

[sway](https://swaywm.org) is i3 on Wayland: same config language, same keys as my old i3 config.
Everything comes from the Ubuntu archive (sway 1.9 on 24.04, 1.11 on 26.04) and the config only
uses what 1.9 has, so it looks the same on every machine. It is not a login screen session: log in on
a text console and start it yourself.

1. `Ctrl+Alt+F3` (from GNOME or its login screen), log in.
2. `gui`: stops GNOME (gdm) when it runs and starts sway. Quit with `Super+Shift+e`, then `y`.
3. `gui gnome` starts the GNOME login screen again.

`gui boot-tty` makes the machine boot into a text console instead of the GNOME login screen,
`gui boot-gnome` undoes that. GNOME stays installed either way.

| Keys                     | What                                          |
|--------------------------|-----------------------------------------------|
| `Super+Return`           | Ghostty                                       |
| `Super+d`                | launcher (fuzzel)                             |
| `Super+j/k/l/;`, arrows  | focus, with `Shift` move                      |
| `Super+1..0`             | workspace, with `Shift` move window there     |
| `Super+h` / `Super+v`    | split horizontal / vertical                   |
| `Super+w` / `s` / `e`    | tabbed / stacked / toggle split               |
| `Super+f`                | fullscreen                                    |
| `Super+r`                | resize mode                                   |
| `Super+Shift+x`          | lock (also after 10 min idle and before suspend) |
| `Print`, `Shift+Print`   | screenshot of a region / the screen to the clipboard |
| `Super+Shift+c` / `e`    | reload config / quit                          |

- Machine specific settings (monitors, scaling, other keyboard layout) go in `~/.config/sway.local`,
  see `templates/sway.local.example`. The keyboard layout comes from `/etc/default/keyboard`.
- Screen sharing (browser, Teams) goes through `xdg-desktop-portal-wlr`, you pick the screen in a
  small menu. X11 only applications run under Xwayland.
- Logs: `journalctl --user -t sway -b`.

## What is in here

| Path                          | What                                                              |
|-------------------------------|-------------------------------------------------------------------|
| `home/.zshrc`, `.zshenv`      | zsh with oh-my-zsh (git plugin), starship prompt, SDKMAN, cargo   |
| `home/.profile`               | PATH, environment, aliases; sources `~/.profile.local`            |
| `home/.tmux.conf`             | `C-a` prefix, vi copy mode, system clipboard + OSC 52 over ssh, `Alt-h/j/k/l` moves between panes and nvim windows |
| `home/.gitconfig`             | git defaults (rebase on pull, zdiff3, rerere, ...); identity in `~/.gitconfig.local` |
| `home/.config/git/ignore`     | global gitignore                                                  |
| `home/.config/starship.toml`  | minimal prompt: host name (only over ssh), path, branch, status, `λ` |
| `home/.config/ghostty/`       | Ghostty terminal config and theme (linked and installed by the `gui` step) |
| `home/.config/sway/`, `i3status/`, `fuzzel/`, `mako/`, `xdg-desktop-portal/` | sway desktop (`gui` step) |
| `home/.local/bin/gui`         | start sway from a text console in place of GNOME                  |
| `home/.config/gh/config.yml`  | GitHub CLI settings (no tokens, those live in `hosts.yml`)        |
| `home/.config/nvim/`          | neovim config (see below)                                         |
| `home/.ideavimrc`             | IdeaVim for all JetBrains IDEs, including which shortcuts go to Vim |
| `home/.local/bin/rerun`       | `rerun <count> '<command>'`: repeat a command until it fails       |
| `home/.local/bin/rview`       | `rview <file>...` in an ssh session opens the files on the desktop (see below) |
| `packages/`                   | apt and SDKMAN package lists                                      |
| `test/`                       | runs the whole install in a fresh Ubuntu container                |

## rview

`rview report.pdf index.html` in an ssh session opens the files on the desktop you ssh from, with
the normal application for the file type. Outside ssh it opens them on the machine itself.

- The desktop runs a listener (`rview.socket`, `rview-receive`). Every interactive ssh login from
  the desktop forwards `/tmp/rview-<user>.sock` on the remote machine to it
  (`~/.config/ssh/rview.conf`, included from `~/.ssh/config`). git, rsync and `ssh host command`
  don't get the forward.
- The files land in `$XDG_RUNTIME_DIR/rview`, which is removed when you log out.
- Set up by `install.sh gui` on the desktop (needs OpenSSH 10+) and `install.sh sshd` on the remote
  machine. Without the sshd setting only the first ssh login gets the socket.
- Remote machines without these dotfiles: copy `home/.local/bin/rview` there, it only needs bash
  and `nc` (or `socat`).
- `remote port forwarding failed` on login: the remote sshd does not allow it or the socket of an
  earlier login is still there (run `install.sh sshd` there).
- Logs of the listener: `journalctl --user -u 'rview*'`.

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

- `~/.gitconfig.local`, `~/.profile.local`, `~/.config/sway.local`, `~/.config/environment.d/`
- `~/.ssh/`, `~/.gnupg/`, `~/.netrc`, `~/.m2/settings.xml`, `~/.config/gh/hosts.yml`, `~/.docker/config.json`
- Company managed software (Intune, Defender, Edge) is installed through the company onboarding
