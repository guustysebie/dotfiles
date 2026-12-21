#!/usr/bin/env bash
# Sets up my CLI environment and dotfiles on an Ubuntu machine, also on machines I ssh into.
# GUI applications are only installed with the optional gui step.
#
# Usage: ./install.sh [step...]
#   update    pull the latest dotfiles and run all steps below again (use this to stay up to date)
#   packages  apt packages from packages/apt.txt
#   docker    Docker engine and CLI
#   tools     oh-my-zsh, starship, rustup, SDKMAN (+ java/maven), neovim, fennel,
#             Claude Code, mcw, scc
#   link      symlink everything in home/ into $HOME (existing files are backed up),
#             the directories in LINKED_DIRS are linked as a whole
#   shell     make zsh the login shell
#   sshd      let a new ssh login replace the rview socket of an earlier one (only with an ssh server)
#   gui       (optional) desktop: sway (Wayland, i3 compatible, packages/gui.txt) started with `gui`
#             from a text console, and the Ghostty terminal (built from source with
#             install-ghostty.sh on Ubuntu 26.04+); links the configs in GUI_DIRS and starts the
#             rview listener (open files from ssh sessions on this machine)
# Without arguments all steps except update and gui run in the order above. Every step can be rerun safely.

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_DIR="$HOME/tools"
ALL_STEPS=(packages docker tools link shell sshd)
# Directories (relative to home/) that are symlinked as a whole instead of file by file,
# so files the program creates itself (e.g. nvim-pack-lock.json) end up in the repo.
LINKED_DIRS=(.config/nvim)
# Directories and files (relative to home/) that belong to GUI applications: skipped by the link
# step and linked as a whole by the gui step.
GUI_DIRS=(.config/ghostty .config/sway .config/i3status .config/fuzzel .config/mako .config/xdg-desktop-portal .local/bin/gui
    .local/bin/rview-receive .config/systemd/user/rview.socket .config/systemd/user/rview@.service .config/ssh/rview.conf)

log() {
    printf '\n\033[1;34m==> %s\033[0m\n' "$*"
}

warn() {
    printf '\033[1;33mwarning: %s\033[0m\n' "$*" >&2
}

has() {
    command -v "$1" > /dev/null 2>&1
}

# Prints the non-empty, non-comment lines of a package list.
read_list() {
    grep -vE '^\s*(#|$)' "$1" | sed 's/\s*#.*$//'
}

# Installs the packages of a package list, skipping the ones this release does not have,
# otherwise one of them fails the whole install.
apt_install_list() {
    local package
    local available=()
    for package in $(read_list "$1"); do
        if apt-cache show "$package" > /dev/null 2>&1; then
            available+=("$package")
        else
            warn "apt package '$package' is not available on this release, skipping it"
        fi
    done
    sudo apt-get install -y "${available[@]}"
}

step_packages() {
    log "apt packages"
    sudo apt-get update
    apt_install_list "$DOTFILES_DIR/packages/apt.txt"

    # Ubuntu ships fd as fdfind
    mkdir -p "$HOME/.local/bin"
    if has fdfind && ! has fd; then
        ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
    fi
}

step_docker() {
    if has docker; then
        return
    fi
    log "docker"
    curl -fsSL https://get.docker.com | sudo sh
}

install_oh_my_zsh() {
    if [[ -d "$HOME/.oh-my-zsh" ]]; then
        return
    fi
    log "oh-my-zsh"
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
        "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
}

install_starship() {
    if has starship; then
        return
    fi
    log "starship"
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y
}

install_rust() {
    if [[ -x "$HOME/.cargo/bin/rustup" ]]; then
        return
    fi
    log "rustup"
    # --no-modify-path: ~/.zshenv and ~/.profile already source ~/.cargo/env
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
}

install_sdkman() {
    if [[ ! -d "$HOME/.sdkman" ]]; then
        log "SDKMAN"
        # rcupdate=false: ~/.zshrc already loads SDKMAN
        curl -fsSL "https://get.sdkman.io?rcupdate=false" | bash
    fi

    log "SDKMAN candidates"
    # sdkman-init.sh does not work with `set -u`
    set +u
    # shellcheck disable=SC1091
    source "$HOME/.sdkman/bin/sdkman-init.sh"
    local candidate version
    local default_java=""
    while read -r candidate version; do
        if [[ "$candidate" == "java" && -z "$default_java" ]]; then
            default_java="$version"
        fi
        if [[ -d "$HOME/.sdkman/candidates/$candidate/$version" ]]; then
            continue
        fi
        sdk install "$candidate" "$version" < /dev/null || warn "could not install $candidate $version, see 'sdk list $candidate'"
    done < <(read_list "$DOTFILES_DIR/packages/sdkman.txt")
    if [[ -n "$default_java" ]]; then
        sdk default java "$default_java" || true
    fi
    set -u
}

install_neovim() {
    # The nvim config uses vim.pack, which needs neovim 0.12+; Ubuntu only ships 0.11
    if has nvim && grep -qE '^NVIM v(0\.(1[2-9]|[2-9][0-9])|[1-9])' <<< "$(nvim --version)"; then
        return
    fi
    log "neovim (build from source, stable tag)"
    mkdir -p "$TOOLS_DIR"
    if [[ ! -d "$TOOLS_DIR/neovim" ]]; then
        git clone https://github.com/neovim/neovim.git "$TOOLS_DIR/neovim"
    fi
    git -C "$TOOLS_DIR/neovim" fetch --tags --force
    git -C "$TOOLS_DIR/neovim" checkout stable
    make -C "$TOOLS_DIR/neovim" CMAKE_BUILD_TYPE=RelWithDebInfo
    sudo make -C "$TOOLS_DIR/neovim" install
}

install_fennel() {
    # The nvim config is partly written in fennel, compiled with home/.config/nvim/compile-all.sh
    if has fennel; then
        return
    fi
    log "fennel"
    sudo luarocks install fennel
}

install_claude_code() {
    if has claude || [[ -x "$HOME/.local/bin/claude" ]]; then
        return
    fi
    log "Claude Code"
    curl -fsSL https://claude.ai/install.sh | bash
}

install_scc() {
    if has scc; then
        return
    fi
    log "scc (latest GitHub release)"
    local arch
    case "$(uname -m)" in
        x86_64) arch=x86_64 ;;
        aarch64 | arm64) arch=arm64 ;;
        *)
            warn "no scc release for $(uname -m), skipping it"
            return
            ;;
    esac
    mkdir -p "$HOME/.local/bin"
    curl -fsSL "https://github.com/boyter/scc/releases/latest/download/scc_Linux_${arch}.tar.gz" \
        | tar -xz -C "$HOME/.local/bin" scc
}

install_mcw() {
    if has mcw || [[ -x "$HOME/.cargo/bin/mcw" ]]; then
        return
    fi
    log "mcw"
    "$HOME/.cargo/bin/cargo" install --git https://github.com/guustysebie/mcw.git
}

step_tools() {
    install_oh_my_zsh
    install_starship
    install_rust
    install_sdkman
    install_neovim
    install_fennel
    install_claude_code
    install_mcw
    install_scc
}

# Symlinks $HOME/<relative_path> to home/<relative_path>, moving whatever is in the way to a backup.
link_into_home() {
    local relative_path="$1"
    local backup_suffix="$2"
    local source_path="$DOTFILES_DIR/home/$relative_path"
    local target="$HOME/$relative_path"

    if [[ -L "$target" && "$(readlink "$target")" == "$source_path" ]]; then
        return
    fi
    mkdir -p "$(dirname "$target")"
    if [[ -e "$target" || -L "$target" ]]; then
        mv "$target" "$target$backup_suffix"
        echo "backed up $target -> $target$backup_suffix"
    fi
    ln -s "$source_path" "$target"
    echo "linked $target"
}

step_link() {
    log "linking dotfiles into $HOME"
    local backup_suffix
    backup_suffix=".bak.$(date +%Y%m%d%H%M%S)"

    local find_args=("$DOTFILES_DIR/home")
    local linked_dir
    for linked_dir in "${LINKED_DIRS[@]}"; do
        link_into_home "$linked_dir" "$backup_suffix"
        find_args+=(-path "$DOTFILES_DIR/home/$linked_dir" -prune -o)
    done
    for linked_dir in "${GUI_DIRS[@]}"; do
        find_args+=(-path "$DOTFILES_DIR/home/$linked_dir" -prune -o)
    done

    local source_file
    while IFS= read -r -d '' source_file; do
        link_into_home "${source_file#"$DOTFILES_DIR/home/"}" "$backup_suffix"
    done < <(find "${find_args[@]}" -type f -print0)

    if [[ ! -f "$HOME/.gitconfig.local" ]]; then
        warn "$HOME/.gitconfig.local is missing, copy templates/gitconfig.local.example and fill in your name and email"
    fi
    if [[ ! -f "$HOME/.profile.local" ]]; then
        warn "$HOME/.profile.local is missing, put your work/machine specific settings there (see templates/profile.local.example)"
    fi
}

step_shell() {
    local zsh_path
    zsh_path="$(command -v zsh)"
    if [[ "$(getent passwd "$(id -un)" | cut -d: -f7)" == "$zsh_path" ]]; then
        return
    fi
    log "login shell -> zsh"
    sudo chsh -s "$zsh_path" "$(id -un)"
}

# rview (home/.local/bin/rview) forwards /tmp/rview-<user>.sock for every ssh login. Without this
# setting the socket of an earlier login stays and blocks the forward of the next login.
step_sshd() {
    local config=/etc/ssh/sshd_config.d/rview.conf
    local setting="StreamLocalBindUnlink yes"
    if [[ ! -x /usr/sbin/sshd || ! -d /etc/ssh/sshd_config.d ]]; then
        return
    fi
    if [[ -f "$config" ]] && grep -qxF "$setting" "$config"; then
        return
    fi
    log "sshd: $setting (needed by rview)"
    printf '# Installed by ~/dotfiles/install.sh: a new ssh login replaces the rview socket of an earlier one\n%s\n' \
        "$setting" | sudo tee "$config" > /dev/null
    if ! sudo /usr/sbin/sshd -t; then
        sudo rm -f "$config"
        warn "sshd does not accept $setting, rview only works for the first ssh login"
        return
    fi
    sudo systemctl try-reload-or-restart ssh.service || warn "could not reload sshd, reload it yourself"
}

# The desktop side of rview: the listener that opens the files and the ssh config that forwards it
setup_rview_listener() {
    log "rview listener (rview <file> in an ssh session opens the file here)"
    if ! systemctl --user daemon-reload || ! systemctl --user enable --now rview.socket; then
        warn "could not start rview.socket, run 'systemctl --user enable --now rview.socket' in your desktop session"
    fi

    local ssh_config="$HOME/.ssh/config"
    local include="Include ~/.config/ssh/rview.conf"
    if [[ -f "$ssh_config" ]] && grep -qxF "$include" "$ssh_config"; then
        return
    fi
    # Older ssh versions do not know 'Match sessiontype' and would stop on every connection
    if ! ssh -G -F "$HOME/.config/ssh/rview.conf" localhost < /dev/null > /dev/null 2>&1; then
        warn "$(ssh -V 2>&1) does not accept ~/.config/ssh/rview.conf (needs OpenSSH 10+), rview cannot send files here"
        return
    fi
    # At the top: an Include after a Host line would only apply to that host
    mkdir -p -m 700 "$HOME/.ssh"
    local new_config
    new_config="$(mktemp)"
    {
        printf '%s\n\n' "$include"
        if [[ -f "$ssh_config" ]]; then
            cat "$ssh_config"
        fi
    } > "$new_config"
    cat "$new_config" > "$ssh_config"
    rm -f "$new_config"
    chmod 600 "$ssh_config"
    echo "added '$include' to $ssh_config"
}

step_gui() {
    log "sway desktop (packages/gui.txt), start it with 'gui' from a text console"
    sudo apt-get update
    apt_install_list "$DOTFILES_DIR/packages/gui.txt"

    log "ghostty"
    # Built from source (install-ghostty.sh) when the release has GTK 4.18+ (Ubuntu 26.04+): the
    # Ubuntu package is a release behind. Older releases (24.04) cannot build it and get the package
    # from the community PPA https://launchpad.net/~mkasberg/+archive/ubuntu/ghostty-ubuntu
    local gtk_version
    gtk_version="$(apt-cache policy libgtk-4-dev 2>/dev/null | sed -n 's/^ *Candidate: //p')"
    if [[ -n "$gtk_version" && "$gtk_version" != "(none)" ]] \
        && dpkg --compare-versions "$gtk_version" ge 4.18; then
        "$DOTFILES_DIR/install-ghostty.sh"
    elif ! has ghostty; then
        sudo apt-get install -y software-properties-common
        sudo add-apt-repository -y ppa:mkasberg/ghostty-ubuntu
        sudo apt-get update
        sudo apt-get install -y ghostty
    fi

    log "linking GUI configs into $HOME"
    local backup_suffix
    backup_suffix=".bak.$(date +%Y%m%d%H%M%S)"
    local gui_dir
    for gui_dir in "${GUI_DIRS[@]}"; do
        link_into_home "$gui_dir" "$backup_suffix"
    done

    setup_rview_listener
}

step_update() {
    log "pulling the latest dotfiles"
    # --autostash / --rebase: local edits and commits made on this machine don't block the pull
    git -C "$DOTFILES_DIR" pull --rebase --autostash
    # Run the freshly pulled script, it can have new steps, tools or packages
    exec "$DOTFILES_DIR/install.sh"
}

main() {
    local steps=("$@")
    if [[ ${#steps[@]} -eq 0 ]]; then
        steps=("${ALL_STEPS[@]}")
    fi

    local step
    for step in "${steps[@]}"; do
        if ! declare -F "step_$step" > /dev/null; then
            echo "unknown step '$step', valid steps: update ${ALL_STEPS[*]} gui" >&2
            exit 2
        fi
    done
    if [[ " ${steps[*]} " == *" update "* && ${#steps[@]} -gt 1 ]]; then
        echo "update already runs all steps, run it on its own: ./install.sh update" >&2
        exit 2
    fi
    for step in "${steps[@]}"; do
        "step_$step"
    done

    log "done (log out and back in when the login shell was just changed to zsh)"
}

main "$@"
