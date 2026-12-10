zcached() {
  local -a extra=()
  # shift 2 leaves arguments unchanged when a -k value is missing, causing a loop.
  while [[ ${1-} == -k ]]; do
    if [[ -z ${2-} ]]; then
      print -u2 "zcached: -k requires a path argument"
      return 2
    fi
    extra+=("$2")
    shift 2
  done

  local name=${1-} bin=${2-}
  shift 2 2>/dev/null || return 2
  [[ -x $bin ]] || return 0

  local cache_dir=${XDG_CACHE_HOME:-$HOME/.cache}/zsh-eval-cache
  local cache=$cache_dir/$name.zsh

  local -a inputs=("$bin" "${extra[@]}")
  local -A st
  local stamp="#" p
  zmodload -F zsh/stat b:zstat 2>/dev/null
  for p in "${inputs[@]}"; do
    zstat -H st -- "$p" 2>/dev/null || st=(mtime 0 size 0)
    stamp+=" ${st[mtime]}:${st[size]}"
  done

  local first=
  [[ -r $cache ]] && IFS= read -r first < $cache
  if [[ $first != $stamp ]]; then
    mkdir -p $cache_dir
    if ! { echo $stamp; "$@" } > $cache.$$ 2>/dev/null; then
      command rm -f $cache.$$
      eval "$("$@")"
      return
    fi
    command mv -f $cache.$$ $cache
  fi
  source $cache
}
