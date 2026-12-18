# Asks to update the dotfiles when new commits are available on GitHub, like oh-my-zsh does.
# Sourced from ~/.zshrc.
#
# - At most once per DOTFILES_UPDATE_INTERVAL_DAYS (default 1) `git fetch` runs in the background,
#   so the shell start never waits for the network.
# - When the fetched branch has new commits, the shell asks to run `install.sh update`.
# - When you answer no, it asks again only when more new commits come in.
# - Set DOTFILES_UPDATE_DISABLED=1 (e.g. in ~/.profile.local) to turn this off.

zmodload zsh/datetime
zmodload -F zsh/stat b:zstat

_dotfiles_fetch_is_due() {
    local fetch_head="$1"
    local interval_seconds=$(( ${DOTFILES_UPDATE_INTERVAL_DAYS:-1} * 24 * 60 * 60 ))
    if [[ ! -f "$fetch_head" ]]; then
        return 0
    fi

    local -a last_fetch
    zstat -A last_fetch +mtime "$fetch_head"
    (( EPOCHSECONDS - last_fetch[1] >= interval_seconds ))
}

_dotfiles_check_for_update() {
    local dotfiles_dir="$1"
    local state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles"
    local declined_file="$state_dir/declined-update"

    if [[ -n "$DOTFILES_UPDATE_DISABLED" || ! -t 0 || ! -t 1 ]]; then
        return
    fi
    if [[ ! -d "$dotfiles_dir/.git" ]]; then
        return
    fi

    local -a git_cmd=(git -C "$dotfiles_dir")
    if _dotfiles_fetch_is_due "$dotfiles_dir/.git/FETCH_HEAD"; then
        # The subshell keeps the background fetch out of the job list, so zsh prints nothing.
        # GIT_TERMINAL_PROMPT=0: never ask for credentials in the background.
        ( GIT_TERMINAL_PROMPT=0 "${git_cmd[@]}" fetch --quiet > /dev/null 2>&1 & )
    fi

    # No upstream branch (detached HEAD, local branch): nothing to compare with
    local upstream_commit
    upstream_commit="$("${git_cmd[@]}" rev-parse --verify --quiet '@{upstream}' 2> /dev/null)" || return

    local new_commit_count
    new_commit_count="$("${git_cmd[@]}" rev-list --count 'HEAD..@{upstream}' 2> /dev/null)" || return
    if (( new_commit_count == 0 )); then
        return
    fi
    if [[ -f "$declined_file" && "$(< "$declined_file")" == "$upstream_commit" ]]; then
        return
    fi

    print -P "%F{blue}[dotfiles]%f $new_commit_count new commit(s) available:"
    "${git_cmd[@]}" --no-pager log --oneline --no-decorate --max-count=10 'HEAD..@{upstream}'

    local answer
    read -r "answer?Update now? [Y/n] "
    if [[ "$answer" == [nN]* ]]; then
        mkdir -p "$state_dir"
        print -r -- "$upstream_commit" > "$declined_file"
        print "Skipped. Update later with: $dotfiles_dir/install.sh update"
        return
    fi

    rm -f "$declined_file"
    "$dotfiles_dir/install.sh" update
    print -P "%F{blue}[dotfiles]%f Open a new shell to load the updated configs."
}

_dotfiles_check_for_update "$1"
unfunction _dotfiles_check_for_update _dotfiles_fetch_is_due
