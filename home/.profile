# ~/.profile: executed by the command interpreter for login shells and sourced from ~/.zshrc.
# Machine or work specific settings (and anything private) go in ~/.profile.local,
# which is sourced at the end and is not part of the dotfiles repo.

# if running bash
if [ -n "$BASH_VERSION" ]; then
    # include .bashrc if it exists
    if [ -f "$HOME/.bashrc" ]; then
        . "$HOME/.bashrc"
    fi
fi

# set PATH so it includes user's private bin if it exists
if [ -d "$HOME/bin" ]; then
    PATH="$HOME/bin:$PATH"
fi

if [ -d "$HOME/.local/bin" ]; then
    PATH="$HOME/.local/bin:$PATH"
fi

# JetBrains Toolbox launcher scripts
export PATH="$PATH:$HOME/.local/share/JetBrains/Toolbox/scripts"

export JAVA_HOME="$HOME/.sdkman/candidates/java/current"
export EDITOR="nvim"
export BROWSER="firefox"

if [ -f "$HOME/.cargo/env" ]; then
    . "$HOME/.cargo/env"
fi

get_git_branch() {
    git rev-parse --abbrev-ref HEAD 2>/dev/null
}

# print the GitHub URL of the origin remote, for ssh and https remotes
get_github_url() {
    remote_url=$(git config --get remote.origin.url)
    if [ -z "$remote_url" ]; then
        echo "No origin remote found" >&2
        return 1
    fi
    echo "https://github.com/$(echo "$remote_url" | sed "s/.*github.com[:\/]//;s/\.git$//")"
}

# open a URL in the browser without blocking the shell
open_in_browser() {
    "$BROWSER" "$1" > /dev/null 2>&1 &
}

# Git
alias gca="git commit -a"
alias gcam="git commit -a --amend"
alias gd="git diff"
alias gdf="git diff --staged"
alias reb="git rebase -i origin/develop~2"
# copy the current branch name to the clipboard
alias cb='get_git_branch | tr -d "\n" | xclip -selection clipboard'

# open the pull requests of the current GitHub repo
op() {
    repo_url=$(get_github_url) || return 1
    open_in_browser "$repo_url/pulls"
}

# open the current GitHub repo
or() {
    repo_url=$(get_github_url) || return 1
    open_in_browser "$repo_url"
}

# open the current branch of the current GitHub repo
orb() {
    repo_url=$(get_github_url) || return 1
    branch=$(get_git_branch)
    if [ -z "$branch" ] || [ "$branch" = "HEAD" ]; then
        echo "Not on a branch" >&2
        return 1
    fi
    open_in_browser "$repo_url/tree/$branch"
}



# Navigation
alias cdu="cd .."
alias todo="nvim ~/.todo.txt"

alias vim="nvim"
alias vi="nvim"



if [ -f "$HOME/.profile.local" ]; then
    . "$HOME/.profile.local"
fi
