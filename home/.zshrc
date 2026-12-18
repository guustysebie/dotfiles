# Oh My Zsh, only used for its plugins: the prompt comes from starship (see below)
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME=""
plugins=(git)
source "$ZSH/oh-my-zsh.sh"

source "$HOME/.profile"

export SDKMAN_DIR="$HOME/.sdkman"
[[ -s "$SDKMAN_DIR/bin/sdkman-init.sh" ]] && source "$SDKMAN_DIR/bin/sdkman-init.sh"

eval "$(starship init zsh)"

# fzf: Ctrl-R history, Ctrl-T file path, Alt-C cd. fd lists the files, it respects .gitignore
if command -v fzf > /dev/null; then
    export FZF_DEFAULT_COMMAND="fd --type f --hidden --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND="fd --type d --hidden --exclude .git"
    source <(fzf --zsh)
fi

# zoxide: `z <part of a path>` goes to the best matching directory you visited before, `zi` picks one with fzf
if command -v zoxide > /dev/null; then
    eval "$(zoxide init zsh)"
fi

# Neovim sessions (nvs / nvs-ls), shipped with https://github.com/guustysebie/nvim
[[ -f "$HOME/.config/nvim/shell/nvs.zsh" ]] && source "$HOME/.config/nvim/shell/nvs.zsh"

# Ask to update the dotfiles when new commits are on GitHub, see lib/check-for-update.zsh.
# ~/.zshrc is a symlink into the repo, :A resolves it to find the repo.
DOTFILES_DIR="${${:-$HOME/.zshrc}:A:h:h}"
[[ -f "$DOTFILES_DIR/lib/check-for-update.zsh" ]] && source "$DOTFILES_DIR/lib/check-for-update.zsh" "$DOTFILES_DIR"
