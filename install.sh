#!/usr/bin/env bash

set -Eeuo pipefail

log() { printf '[mydevsetup] %s\n' "$*"; }
die() { printf '[mydevsetup] Erro: %s\n' "$*" >&2; exit 1; }
exists() { [[ -e "$1" || -L "$1" ]]; }

download() {
  curl -q --fail --silent --show-error --location \
    --proto '=https' --proto-redir '=https' --tlsv1.2 \
    --connect-timeout 15 --max-time 300 --retry 2 "$@"
}

fetch_asset() {
  local repo=$1 tag=$2 pattern=$3 output=$4
  local metadata name digest
  metadata=$(download "https://api.github.com/repos/$repo/releases/tags/$tag")
  read -r name digest < <(jq -er --arg pattern "$pattern" '
    [.assets[] | select(.name | test($pattern))]
    | if length == 1 then .[0] | [.name, .digest] | @tsv
      else error("esperado exatamente um arquivo para a arquitetura") end
  ' <<< "$metadata") || die "Arquivo da release não encontrado: $repo $tag"
  [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || die "SHA-256 ausente: $repo $tag"
  download --output "$output" "https://github.com/$repo/releases/download/$tag/$name"
  printf '%s  %s\n' "${digest#sha256:}" "$output" | sha256sum --check --status \
    || die "SHA-256 inválido: $name"
}

clone() {
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 \
    git -c credential.helper= -c core.hooksPath=/dev/null \
    clone --quiet --depth 1 -- "https://github.com/$1.git" "$2"
}

# Cada entrega é preparada no mesmo sistema de arquivos do destino.
install_dir() (
  local destination=$1 prepare=$2 stage
  shift 2
  if exists "$destination"; then
    log "Mantido: $destination"
    return
  fi
  mkdir -p -- "$(dirname -- "$destination")"
  stage=$(mktemp -d -- "$(dirname -- "$destination")/.mydevsetup.XXXXXXXX")
  "$prepare" "$stage" "$@"
  mv -nT -- "$stage/result" "$destination"
  if exists "$stage/result"; then
    log "Mantido: $destination"
    log "Preparação temporária preservada: $stage"
  else
    log "Instalado: $destination"
    rmdir -- "$stage"
  fi
)

prepare_repo() {
  clone "$2" "$1/result"
}

prepare_ohmyzsh() {
  local stage=$1
  clone ohmyzsh/ohmyzsh "$stage/result"
  clone zsh-users/zsh-autosuggestions "$stage/result/custom/plugins/zsh-autosuggestions"
  clone zsh-users/zsh-syntax-highlighting "$stage/result/custom/plugins/zsh-syntax-highlighting"
}

prepare_lazyvim() {
  local stage=$1
  download --output "$stage/lazyvim-starter.tar.gz" \
    "https://github.com/LazyVim/starter/archive/refs/heads/main.tar.gz"
  mkdir -- "$stage/result"
  tar --extract --gzip --file "$stage/lazyvim-starter.tar.gz" \
    --directory "$stage/result" --strip-components=1 \
    --no-same-owner --no-same-permissions
  unlink -- "$stage/lazyvim-starter.tar.gz"
}

prepare_neovim() {
  local stage=$1
  fetch_asset neovim/neovim "$nvim_tag" \
    "^nvim-linux-$nvim_arch[.]tar[.]gz$" "$stage/nvim.tar.gz"
  mkdir -- "$stage/result"
  tar --extract --gzip --file "$stage/nvim.tar.gz" --directory "$stage/result" \
    --strip-components=1 --no-same-owner --no-same-permissions
  unlink -- "$stage/nvim.tar.gz"
  "$stage/result/bin/nvim" --headless -u NONE -i NONE \
    '+lua assert(jit, "Neovim precisa de LuaJIT")' '+qa!'
}

prepare_tree_sitter() {
  local stage=$1
  fetch_asset tree-sitter/tree-sitter "$tree_tag" \
    "^tree-sitter-linux-$tree_arch[.]gz$" "$stage/tree-sitter.gz"
  mkdir -- "$stage/result"
  gzip -dc -- "$stage/tree-sitter.gz" > "$stage/result/tree-sitter"
  unlink -- "$stage/tree-sitter.gz"
  chmod u+x -- "$stage/result/tree-sitter"
  "$stage/result/tree-sitter" --version
}

write_config() (
  local destination=$1 staged
  if exists "$destination"; then
    log "Mantido: $destination"
    return
  fi
  staged=$(mktemp -- "$(dirname -- "$destination")/.mydevsetup.XXXXXXXX")
  trap 'unlink -- "$staged"' EXIT
  cat > "$staged"
  if ln -T -- "$staged" "$destination"; then
    log "Criado: $destination"
  elif exists "$destination"; then
    log "Mantido: $destination"
  else
    die "Não foi possível criar $destination"
  fi
)

link_binary() {
  local source=$1 destination=$2
  [[ -x $source ]] || die "Binário indisponível: $source"
  if exists "$destination"; then
    [[ $(readlink -- "$destination") == "$source" ]] \
      || die "Já existe outro arquivo em $destination. Resolva o conflito e rode novamente."
  else
    ln -sT -- "$source" "$destination"
  fi
}

main() {
  case "${1:-}" in
    --help|-h) printf 'Uso: bash install.sh [--help]\n'; return ;;
    '') ;;
    *) die "Opção desconhecida: $1" ;;
  esac
  [[ $# -eq 0 ]] || die 'Argumentos inesperados.'
  (( EUID != 0 )) || die 'Execute com sua conta normal. Só o APT usa sudo.'
  [[ $(uname -s) == Linux && -r /etc/os-release ]] || die 'Sistema esperado: Ubuntu ou Debian.'
  local ID= ID_LIKE=
  source /etc/os-release
  case " $ID ${ID_LIKE} " in
    *" ubuntu "*|*" debian "*) ;;
    *) die 'Distribuição esperada: Ubuntu, Debian ou derivada com APT.' ;;
  esac

  local nvim_arch tree_arch
  local nvim_tag=v0.11.6 tree_tag=v0.26.12
  case "$(uname -m)" in
    x86_64) nvim_arch=x86_64; tree_arch=x64 ;;
    aarch64) nvim_arch=arm64; tree_arch=arm64 ;;
    *) die 'Arquitetura esperada: x86_64 ou aarch64.' ;;
  esac

  local config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
  local data_home=${XDG_DATA_HOME:-"$HOME/.local/share"}
  local zsh_dir=${ZDOTDIR:-"$HOME"}
  local nvim_app=${NVIM_APPNAME:-nvim}
  local bin_dir="$HOME/.local/bin" data_dir="$data_home/mydevsetup"
  [[ $HOME == /* && $config_home == /* && $data_home == /* && $zsh_dir == /* ]] \
    || die 'HOME, XDG_CONFIG_HOME, XDG_DATA_HOME e ZDOTDIR devem ser caminhos absolutos.'
  [[ $nvim_app =~ ^[a-zA-Z0-9_-][a-zA-Z0-9_.-]*$ ]] || die 'NVIM_APPNAME inválido para este instalador.'

  umask 022
  mkdir -p -- "$data_dir" "$bin_dir" "$zsh_dir"
  local lock_fd
  exec {lock_fd}>>"$data_dir/install.lock"
  flock -n "$lock_fd" || die 'Outra instalação está em andamento.'

  local pkg
  local -a missing=()
  for pkg in ca-certificates git curl jq zsh tmux ripgrep fd-find fzf build-essential unzip; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null) != installed ]]; then
      missing+=("$pkg")
    fi
  done
  if (( ${#missing[@]} > 0 )); then
    command -v sudo >/dev/null || die 'Instale sudo ou providencie os pacotes do APT listados no README.'
    log "Pacotes APT: ${missing[*]}"
    sudo apt-get update
    sudo apt-get install -y --no-install-recommends "${missing[@]}"
  fi

  install_dir "$data_dir/neovim-$nvim_tag" prepare_neovim
  install_dir "$data_dir/tree-sitter-$tree_tag" prepare_tree_sitter
  link_binary "$data_dir/neovim-$nvim_tag/bin/nvim" "$bin_dir/nvim"
  link_binary "$data_dir/tree-sitter-$tree_tag/tree-sitter" "$bin_dir/tree-sitter"
  if ! exists "$bin_dir/fd" && ! command -v fd >/dev/null; then
    link_binary "$(command -v fdfind)" "$bin_dir/fd"
  fi

  install_dir "$HOME/.oh-my-zsh" prepare_ohmyzsh
  if [[ -f "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]]; then
    write_config "$zsh_dir/.zshrc" <<'ZSHRC'
export PATH="$HOME/.local/bin:$PATH"
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
zstyle ':omz:update' mode disabled

plugins=(git)
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  if [[ -f "$ZSH/custom/plugins/$plugin/$plugin.plugin.zsh" ]]; then
    plugins+=("$plugin")
  fi
done
unset plugin
source "$ZSH/oh-my-zsh.sh"
ZSHRC
  else
    log 'Oh My Zsh existente preservado. Confira sua configuração de Zsh.'
  fi

  install_dir "$config_home/$nvim_app" prepare_lazyvim
  install_dir "$HOME/.tmux/plugins/tpm" prepare_repo tmux-plugins/tpm
  if exists "$config_home/tmux/tmux.conf"; then
    log "Mantido: $config_home/tmux/tmux.conf"
  else
    write_config "$HOME/.tmux.conf" <<'TMUXCONF'
set -g mouse on
set -g history-limit 10000
setw -g mode-keys vi
set -g @plugin 'tmux-plugins/tpm'
run-shell '"$HOME/.tmux/plugins/tpm/tpm"'
TMUXCONF
  fi

  log 'Concluído. Abra o zsh e depois nvim. O LazyVim baixa os plugins na primeira abertura.'
}

# A instalação só é chamada após o Bash ler todas as funções.
main "$@"
