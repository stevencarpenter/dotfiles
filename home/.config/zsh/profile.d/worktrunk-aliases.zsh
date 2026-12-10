# `wt switch -x` expands template vars in its argument before exec
# (see `wt switch --help` → "Supports hook template variables"), which is what
# makes the `{{ worktree_path }}` in `wsi` resolve to the just-created path.

alias wsc='wt switch --create -x claude'

alias wsi='wt switch --create -x "idea {{ worktree_path }}"'

alias ws='wt switch'
alias wl='wt list'
alias wm='wt merge'
