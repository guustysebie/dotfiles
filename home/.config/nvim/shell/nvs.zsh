# Neovim sessions, a tmux replacement. Load it from ~/.zshrc with:
#   source ~/.config/nvim/shell/nvs.zsh
#
# nvs [name]  start a named session, or reattach to it when it is already running (default name: main)
# nvs-ls      list the running sessions
# :detach     inside neovim leaves the session (and its terminals) running in the background

nvs() {
    local sock="${XDG_RUNTIME_DIR:-/tmp}/nvim-${1:-main}.sock"
    if nvim --server "$sock" --remote-expr 1 >/dev/null 2>&1; then
        nvim --server "$sock" --remote-ui
    else
        # remove a socket left behind by a session that crashed
        rm -f "$sock"
        nvim --listen "$sock"
    fi
}

nvs-ls() {
    local sock
    for sock in "${XDG_RUNTIME_DIR:-/tmp}"/nvim-*.sock(N); do
        if nvim --server "$sock" --remote-expr 1 >/dev/null 2>&1; then
            echo "${${sock:t:r}#nvim-}"
        fi
    done
}
