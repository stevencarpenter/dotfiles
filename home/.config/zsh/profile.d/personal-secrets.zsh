if [[ -r "$XDG_CONFIG_HOME/zsh/.personal.env" ]]; then
  set -a
  source -- "$XDG_CONFIG_HOME/zsh/.personal.env"
  set +a
fi
