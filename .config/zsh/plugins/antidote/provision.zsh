VI_MODE_SET_CURSOR=true

zsh_plugins=(
  "zsh-users/zsh-autosuggestions"
  "zsh-users/zsh-completions"
  "Aloxaf/fzf-tab"
  "getantidote/use-omz"

  "ohmyzsh/ohmyzsh path:plugins/mise"

  "ohmyzsh/ohmyzsh path:lib"
  "ohmyzsh/ohmyzsh path:plugins/aws"
  "ohmyzsh/ohmyzsh path:plugins/brew"
  "ohmyzsh/ohmyzsh path:plugins/command-not-found"
  "ohmyzsh/ohmyzsh path:plugins/dotnet"
  "ohmyzsh/ohmyzsh path:plugins/gh"
  "ohmyzsh/ohmyzsh path:plugins/git"
  "ohmyzsh/ohmyzsh path:plugins/gnu-utils"
  "ohmyzsh/ohmyzsh path:plugins/golang"
  "ohmyzsh/ohmyzsh path:plugins/kubectl"
  "ohmyzsh/ohmyzsh path:plugins/mvn"
  "ohmyzsh/ohmyzsh path:plugins/terraform"
  "ohmyzsh/ohmyzsh path:plugins/uv"
  "ohmyzsh/ohmyzsh path:plugins/vagrant"
  "ohmyzsh/ohmyzsh path:plugins/vi-mode"
  "ohmyzsh/ohmyzsh path:plugins/web-search"
)

if [ -d /opt/homebrew/bin ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

if (($+commands[tmux])) && [[ -t 0 ]]; then
  # Rex is already a multiplexer (it sets REX_BLOCK in every terminal), so don't
  # nest tmux inside it. Set false explicitly: an exported `true` can leak into
  # Rex's server environment if the rex CLI starts it from a tmux shell.
  if [[ -n "$REX_BLOCK" ]]; then
    export ZSH_TMUX_AUTOSTART=false
  else
    export ZSH_TMUX_AUTOSTART=true
    export ZSH_TMUX_DEFAULT_SESSION_NAME=main
  fi
  zsh_plugins+=("ohmyzsh/ohmyzsh path:plugins/tmux")
fi

zsh_config_root="${XDG_CONFIG_HOME:-${HOME}/.config}/zsh"

if [ ! -d "${zsh_config_root}" ]; then
  mkdir -p "${zsh_config_root}"
fi

antidote_dir="${zsh_config_root}/_antidote"

if [ ! -d "${antidote_dir}" ]; then
  git clone --depth=1 https://github.com/mattmc3/antidote.git "${antidote_dir}"
fi

fpath=("${antidote_dir}/functions" ${fpath})
autoload -Uz antidote

zsh_plugins_root="${zsh_config_root}/plugins/antidote/plugins"
if [ ! -f "${zsh_plugins_root}.txt" ]; then
  touch "${zsh_plugins_root}.txt"
fi

if [ ! -f "${zsh_plugins_root}.zsh" ]; then
  touch "${zsh_plugins_root}.zsh"
fi

if ! cmp -s <(printf '%s\n' "${zsh_plugins[@]}") "${zsh_plugins_root}.txt" || ! test -d "$(antidote home)"; then
  printf '%s\n' "${zsh_plugins[@]}" >"${zsh_plugins_root}.txt"
  antidote bundle <"${zsh_plugins_root}.txt" >|"${zsh_plugins_root}.zsh"
fi

() {
  # Plugins probe PATH at startup. Give them the active tools without shims
  # that can also name tools no config selects in this directory.
  local -x MISE_ACTIVATE_SHIMS=false
  local user_shims="${MISE_SHIMS_DIR:-${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims}"
  local system_shims="${MISE_SYSTEM_SHIMS_DIR:-${MISE_SYSTEM_DATA_DIR:-/usr/local/share/mise}/shims}"
  path=("${(@)path:#$user_shims}")
  path=("${(@)path:#$system_shims}")
  source "${zsh_plugins_root}.zsh"
}

if (($+functions[_mise_hook])); then
  _mise_hook --force
fi

zstyle ':omz:lib:theme-and-appearance' gnu-ls yes
