#!/usr/bin/env bash
# Checks that install.sh left a working environment. Runs inside the test container.
# The checks are zsh snippets in single quotes on purpose: they expand inside zsh, not here
# shellcheck disable=SC2016
set -u

failures=0

check() {
    local description="$1"
    shift
    if output="$("$@" 2>&1)"; then
        printf '\033[1;32mok\033[0m   %s: %s\n' "$description" "$(head -1 <<< "$output")"
    else
        printf '\033[1;31mFAIL\033[0m %s\n%s\n' "$description" "$output"
        failures=$((failures + 1))
    fi
}

# Everything is checked through an interactive zsh, the way a login over ssh would see it
in_zsh() {
    zsh -i -c "$1"
}

check "login shell is zsh" bash -c '[[ "$(getent passwd "$(id -un)" | cut -d: -f7)" == */zsh ]]'
check "zshrc is linked" test -L "$HOME/.zshrc"
check "nvim config is linked" test -L "$HOME/.config/nvim"
check "starship prompt" in_zsh 'print -r -- $PROMPT | grep starship'
check "aliases from .profile" in_zsh 'alias gca'
check "nvs from the nvim config" in_zsh 'whence -w nvs | grep function'
check "java 21" in_zsh 'java -version 2>&1 | grep "\"21\."'
check "maven" in_zsh 'mvn -v'
check "cargo" in_zsh 'cargo --version'
check "mcw" in_zsh 'command -v mcw'
check "neovim 0.12+" in_zsh 'nvim --version | grep -E "^NVIM v0\.(1[2-9])"'
check "fennel" in_zsh 'fennel --version'
check "claude" in_zsh 'claude --version'
check "gh" in_zsh 'gh --version'
check "fd" in_zsh 'fd --version'
check "fzf key bindings" in_zsh 'bindkey "^R" | grep fzf'
check "zoxide" in_zsh 'whence -w z | grep -E "function|alias"'
check "rview" in_zsh 'command -v rview'
check "btop" in_zsh 'btop --version'
check "dotnet" in_zsh 'dotnet --version'
check "nvim installs its plugins" in_zsh \
    'nvim --headless -c "lua io.write(#vim.pack.get() .. \" plugins\")" -c qa'

if [[ $failures -gt 0 ]]; then
    printf '\n%d check(s) failed\n' "$failures"
    exit 1
fi
printf '\nall checks passed\n'
