# brew/mise/fzf/zoxide regenerate their init script by spawning their binary on
# every shell start. Cache the generated script instead and only regenerate
# when missing or the binary itself has been updated.
_zsh_init_cache_dir="${XDG_CACHE_HOME:-${HOME}/.cache}/zsh-init"
mkdir -p "$_zsh_init_cache_dir"
_cached_init() {
  local name="$1" cmd="$2" bin="$3"
  local cache_file="${_zsh_init_cache_dir}/${name}.zsh"
  local bin_path="$(command -v "$bin")"
  if [[ ! -s "$cache_file" || ( -n "$bin_path" && "$cache_file" -ot "$bin_path" ) ]]; then
    eval "$cmd" >| "$cache_file"
  fi
  source "$cache_file"
}

if [[ $OSTYPE == darwin* ]]; then
  # Casks go to ~/Applications (no admin needed), matching Brewfile.gui.
  export HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"
  if [ -d /opt/homebrew ]; then
    _cached_init brew '/opt/homebrew/bin/brew shellenv' /opt/homebrew/bin/brew
  elif [ -d /usr/local/Homebrew ]; then
    _cached_init brew '/usr/local/Homebrew/bin/brew shellenv' /usr/local/Homebrew/bin/brew
  elif [ -d ${HOME}/.local/opt/homebrew ]; then
    _cached_init brew '${HOME}/.local/opt/homebrew/bin/brew shellenv' ${HOME}/.local/opt/homebrew/bin/brew
    # Custom prefix (~/.local) forces source builds for non-relocatable
    # formulae (python, gcc). Those apply patches that only resolve against a
    # real tap repo, not the JSON API, so use the locally-tapped homebrew/core.
    export HOMEBREW_NO_INSTALL_FROM_API=1
  fi
fi

# Shell code pins: zinit, every plugin and the Oh My Zsh snippets run at these
# exact commits (a commit hash names its exact content). New installs check them
# out here and via ver"" in 10_plugins.zsh; `make update` moves existing ones to
# them (`zinit update` would follow the branch head instead). Renovate bumps
# them (renovate.json); each line's comment names the branch it tracks. Keep
# the "  owner/repo <sha>" line shape: .make.d/10_base.mk and renovate.json parse
# it, and `make test` checks every plugin load in 10_plugins.zsh names a pin.
typeset -A _zinit_pins=(
  # renovate: branch=main
  zdharma-continuum/zinit 36a5d29d7f95a31dbda7e4774210587ba7541586
  # renovate: branch=master
  Aloxaf/fzf-tab 291ed60301aa26b20159aca0c37d2c0df0c56cc7
  # renovate: branch=master
  jeffreytse/zsh-vi-mode 6c5bb4312ee17a7222a6a9cef1d7c0e5b8ad58ea
  # renovate: branch=master
  ohmyzsh/ohmyzsh 632ed7fc4db05c69070e0aae261a16c0401ce89a
  # renovate: branch=master
  zsh-users/zsh-autosuggestions 85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5
  # renovate: branch=master
  zsh-users/zsh-completions 1279cbab65f8bbd189e0e07d0afe9cbe284a056d
  # renovate: branch=master
  zsh-users/zsh-syntax-highlighting 85d8df2429db0a1eba933f2d4d1f06ed4782f2ae
)

# Define zinit home directory
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
# Download Zinit at its pinned commit, if it's not there yet. Clone and check
# out in a scratch dir and only then move it into place, so an interrupted or
# failed checkout never leaves an unpinned zinit for later shells to source.
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   _zinit_tmp="$(mktemp -d)/zinit.git"
   if git clone -q https://github.com/zdharma-continuum/zinit.git "$_zinit_tmp" &&
      git -C "$_zinit_tmp" -c advice.detachedHead=false checkout -q "${_zinit_pins[zdharma-continuum/zinit]}"; then
      mv "$_zinit_tmp" "$ZINIT_HOME"
   else
      print -u2 "zinit: could not install the pinned commit; plugins will not load"
   fi
   unset _zinit_tmp
fi

# Source zinit
source "${ZINIT_HOME}/zinit.zsh"

# Load completions. The full compinit security scan (stat'ing every file on
# fpath) is slow enough to notice on every shell start, so only pay for it
# once a day; otherwise trust the existing dump via `-C`. compinit leaves an
# unchanged dump untouched, so touch it to restart the 24h window.
autoload -Uz compinit
_zcompdump="${HOME}/.zcompdump"
_zcompdump_stale=( ${_zcompdump}(N.mh+24) )  # glob: [[ ]] never expands one
if (( ${#_zcompdump_stale} )); then
  compinit && touch "$_zcompdump"
else
  compinit -C
fi
unset _zcompdump _zcompdump_stale

zinit cdreplay -q
