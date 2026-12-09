#!/usr/bin/env bash
# Sets up a fresh Ubuntu machine with my tools and dotfiles.
#
# Usage: ./install.sh [step...]
#   packages  apt packages from packages/apt.txt and snaps from packages/snap.txt
#   apps      desktop apps that ship their own apt repo (Chrome, 1Password, Zoom, Slack, Docker)
#   tools     oh-my-zsh, starship, rustup, SDKMAN (+ java/maven), neovim, fennel,
#             Claude Code, JetBrains Toolbox, mcw, Hack Nerd Font
#   link      symlink everything in home/ into $HOME (existing files are backed up),
#             the directories in LINKED_DIRS are linked as a whole
#   gnome     load gnome/settings.ini with dconf
#   shell     make zsh the login shell
# Without arguments all steps run in the order above. Every step can be rerun safely.

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_DIR="$HOME/tools"
ALL_STEPS=(packages apps tools link gnome shell)
# Directories (relative to home/) that are symlinked as a whole instead of file by file,
# so files the program creates itself (e.g. nvim-pack-lock.json) end up in the repo.
LINKED_DIRS=(.config/nvim)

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

install_deb_from_url() {
    local url="$1"
    local deb
    deb="$(mktemp --suffix=.deb)"
    curl -fsSL "$url" -o "$deb"
    sudo apt-get install -y "$deb"
    rm -f "$deb"
}

step_packages() {
    log "apt packages"
    sudo apt-get update
    # shellcheck disable=SC2046
    sudo apt-get install -y $(read_list "$DOTFILES_DIR/packages/apt.txt")

    # Ubuntu ships fd as fdfind
    mkdir -p "$HOME/.local/bin"
    if has fdfind && ! has fd; then
        ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
    fi

    log "snap packages"
    local snap_name
    for snap_name in $(read_list "$DOTFILES_DIR/packages/snap.txt"); do
        sudo snap install "$snap_name"
    done
}

step_apps() {
    log "desktop apps"
    if ! has google-chrome; then
        install_deb_from_url "https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"
    fi
    if ! has 1password; then
        install_deb_from_url "https://downloads.1password.com/linux/debian/amd64/stable/1password-latest.deb"
    fi
    if ! has zoom; then
        install_deb_from_url "https://zoom.us/client/latest/zoom_amd64.deb"
    fi
    if ! has slack; then
        sudo snap install slack
    fi
    if ! has docker; then
        curl -fsSL https://get.docker.com | sudo sh
    fi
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

install_jetbrains_toolbox() {
    if [[ -d "$HOME/.local/share/JetBrains/Toolbox" ]]; then
        return
    fi
    log "JetBrains Toolbox"
    mkdir -p "$TOOLS_DIR"
    local archive="$TOOLS_DIR/jetbrains-toolbox.tar.gz"
    curl -fsSL "https://data.services.jetbrains.com/products/download?platform=linux&code=TBA" -o "$archive"
    tar -xzf "$archive" -C "$TOOLS_DIR"
    rm -f "$archive"
    # The first start installs the Toolbox into ~/.local/share/JetBrains/Toolbox and adds it to autostart
    local launcher
    launcher="$(find "$TOOLS_DIR" -maxdepth 3 -type f -name jetbrains-toolbox -path '*jetbrains-toolbox-*' | head -1)"
    nohup "$launcher" > /dev/null 2>&1 &
}

install_mcw() {
    if has mcw || [[ -x "$HOME/.cargo/bin/mcw" ]]; then
        return
    fi
    log "mcw"
    "$HOME/.cargo/bin/cargo" install --git https://github.com/guustysebie/mcw.git
}

install_nerd_font() {
    local font_dir="$HOME/.local/share/fonts/HackNerdFont"
    if [[ -d "$font_dir" ]]; then
        return
    fi
    log "Hack Nerd Font"
    local archive
    archive="$(mktemp --suffix=.zip)"
    curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.zip -o "$archive"
    mkdir -p "$font_dir"
    unzip -oq "$archive" -d "$font_dir"
    rm -f "$archive"
    fc-cache -f "$font_dir"
}

step_tools() {
    install_oh_my_zsh
    install_starship
    install_rust
    install_sdkman
    install_neovim
    install_fennel
    install_claude_code
    install_jetbrains_toolbox
    install_mcw
    install_nerd_font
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

step_gnome() {
    if ! has dconf; then
        warn "dconf not found, skipping GNOME settings"
        return
    fi
    log "GNOME settings"
    dconf load / < "$DOTFILES_DIR/gnome/settings.ini"
}

step_shell() {
    local zsh_path
    zsh_path="$(command -v zsh)"
    if [[ "$(getent passwd "$USER" | cut -d: -f7)" == "$zsh_path" ]]; then
        return
    fi
    log "login shell -> zsh"
    chsh -s "$zsh_path"
}

main() {
    local steps=("$@")
    if [[ ${#steps[@]} -eq 0 ]]; then
        steps=("${ALL_STEPS[@]}")
    fi

    local step
    for step in "${steps[@]}"; do
        if ! declare -F "step_$step" > /dev/null; then
            echo "unknown step '$step', valid steps: ${ALL_STEPS[*]}" >&2
            exit 2
        fi
    done
    for step in "${steps[@]}"; do
        "step_$step"
    done

    log "done, log out and back in to start using zsh"
}

main "$@"
