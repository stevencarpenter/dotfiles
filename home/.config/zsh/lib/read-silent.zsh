# zsh 5.9.3 `read -s` echoes typed input. Turn echo off with stty around it.
# Any argument like -*s* counts as silent: a false match only hides echo.
# Locals carry a prefix because `builtin read` assigns to the caller's names.
function read() {
  local _rs_silent= _rs_fd=0 _rs_next= _rs_arg _rs_tty
  for _rs_arg in "$@"; do
    if [[ -n $_rs_next ]]; then
      _rs_fd=$_rs_arg _rs_next=
      continue
    fi
    case $_rs_arg in
      -*s*) _rs_silent=1 ;;
    esac
    case $_rs_arg in
      -*u)       _rs_next=1 ;;
      -*u[0-9]*) _rs_fd=${_rs_arg##*u} ;;
    esac
  done
  if [[ -z $_rs_silent || $_rs_fd != [0-9]* || ! -t $_rs_fd ]] ||
     { [[ -o zle ]] && zle } ||
     ! { _rs_tty=$(command -p stty -g 2>/dev/null) } <&$_rs_fd; then
    builtin read "$@"
    return
  fi
  {
    if ! command -p stty -echo <&$_rs_fd; then
      print -u2 'read: cannot turn off terminal echo; refusing to read silently'
      return 1
    fi
    builtin read "$@"
  } always {
    command -p stty "$_rs_tty" <&$_rs_fd
  }
}
