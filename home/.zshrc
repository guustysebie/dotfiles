# Oh My Zsh, only used for its plugins: the prompt comes from starship (see below)
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME=""
plugins=(git)
source "$ZSH/oh-my-zsh.sh"

source "$HOME/.profile"
autoload -Uz compinit && compinit

export SDKMAN_DIR="$HOME/.sdkman"
[[ -s "$SDKMAN_DIR/bin/sdkman-init.sh" ]] && source "$SDKMAN_DIR/bin/sdkman-init.sh"

eval "$(starship init zsh)"

# Neovim sessions (nvs / nvs-ls), shipped with https://github.com/guustysebie/nvim
[[ -f "$HOME/.config/nvim/shell/nvs.zsh" ]] && source "$HOME/.config/nvim/shell/nvs.zsh"

# Ask to update the dotfiles when new commits are on GitHub, see lib/check-for-update.zsh.
# ~/.zshrc is a symlink into the repo, :A resolves it to find the repo.
DOTFILES_DIR="${${:-$HOME/.zshrc}:A:h:h}"
[[ -f "$DOTFILES_DIR/lib/check-for-update.zsh" ]] && source "$DOTFILES_DIR/lib/check-for-update.zsh" "$DOTFILES_DIR"
