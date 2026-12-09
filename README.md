# mydevsetup

Instala um ambiente de terminal para Ubuntu, Debian e distribuições derivadas com APT. Inclui Zsh, Oh My Zsh, Neovim com LazyVim e tmux com TPM. As configurações iniciais são genéricas e ficam dentro do instalador.

## Requisitos

- Ubuntu 24.04 ou Debian 13 como bases propostas, em x86-64 ou ARM64.
- Bash, `curl`, certificados CA e acesso ao GitHub e aos repositórios APT da distribuição.
- Conta comum com acesso a `sudo` para instalar os pacotes de sistema que estiverem faltando.

## Testar a cópia local

No diretório `mydevsetup`, revise `install.sh` e execute:

```bash
bash -n install.sh
bash install.sh
```

O instalador usa `sudo` somente para o APT. Em uma máquina mínima, os pacotes usados são:

```text
ca-certificates git curl jq zsh tmux ripgrep fd-find fzf build-essential unzip
```

## Instalar pelo GitHub

Os exemplos abaixo passam a funcionar após publicar o arquivo em
`iagobragadasilva/mydevsetup`, na branch `main` de um repositório público.
Para revisar a mesma cópia que será executada, baixe primeiro:

```bash
curl -q --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL \
  https://raw.githubusercontent.com/iagobragadasilva/mydevsetup/main/install.sh \
  -o install.sh
less install.sh
bash -n install.sh && bash install.sh
```

Para instalação direta, rode este comando em Bash:

```bash
(
  set -o pipefail
  curl -q --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL \
    https://raw.githubusercontent.com/iagobragadasilva/mydevsetup/main/install.sh |
    bash
)
```

A instalação direta executa código remoto com os privilégios da sua conta.
Para reutilizar uma revisão aprovada, troque `main` na URL pelo SHA completo
do commit revisado.

## O que é instalado

| Componente | Configuração inicial |
| --- | --- |
| Zsh e Oh My Zsh | Tema `robbyrussell`, plugin interno `git`, `zsh-autosuggestions` e `zsh-syntax-highlighting`. |
| Neovim e LazyVim | Neovim 0.11.6, CLI Tree-sitter 0.26.12 e o starter oficial do LazyVim. |
| tmux e TPM | Mouse habilitado, 10 mil linhas de histórico e atalhos vi no modo de cópia. O TPM fica pronto para gerenciar plugins que você adicionar. |

Os binários oficiais são conferidos com o SHA-256 informado pela API de
releases do GitHub. A verificação depende da confiança no GitHub e nos
projetos de origem. Os componentes clonados seguem as branches padrão dos
projetos e os pacotes APT seguem os repositórios do sistema. Assim, instalações
novas podem receber versões diferentes dos plugins.

O instalador preserva destinos existentes, inclusive links simbólicos, e
mostra quais manteve. Em um computador já configurado, integre os trechos
desejados manualmente. Componentes instalados são ignorados nas reexecuções.
Se uma etapa falhar, corrija a causa e execute o instalador novamente. Os
arquivos temporários da etapa com falha são mantidos para inspeção; o instalador
não os apaga recursivamente nem os reutiliza automaticamente.

| Destino padrão | Conteúdo |
| --- | --- |
| `~/.zshrc` | Configuração inicial do Zsh. Se `ZDOTDIR` estiver exportada, usa esse diretório. |
| `~/.oh-my-zsh` | Oh My Zsh e seus plugins. |
| `~/.config/nvim` | Starter do LazyVim. Respeita `XDG_CONFIG_HOME` e `NVIM_APPNAME` exportadas. |
| `~/.local/share/mydevsetup` | Binários versionados. Respeita `XDG_DATA_HOME` exportada. |
| `~/.local/bin` | Links para os binários locais de Neovim e Tree-sitter e para o comando `fd` quando necessário. |
| `~/.tmux.conf` e `~/.tmux/plugins/tpm` | Configuração e gerenciador de plugins. Uma configuração em `$XDG_CONFIG_HOME/tmux/tmux.conf` também é preservada. |

## Primeiro uso

1. Abra `zsh`. O instalador mantém seu shell de login. Se quiser adotar o Zsh
   como padrão, rode `chsh -s "$(command -v zsh)"` usando sua conta normal.
2. Abra `nvim` para o LazyVim baixar os plugins e rode `:LazyHealth` no editor.
   Se seu arquivo de shell já existia, confira se `~/.local/bin` vem antes de
   `/usr/bin` no `PATH`. Para abrir diretamente, use `~/.local/bin/nvim`.
3. Abra `tmux`. Para instalar plugins que você adicionar ao `tmux.conf`, recarregue
   a configuração e pressione prefixo + `I` maiúsculo. O prefixo padrão é `Ctrl+b`.

Ao personalizar o repositório, mantenha apenas configurações revisadas e genéricas
no Git. Guarde tokens, chaves e scripts privados fora do diretório do projeto.

## Projetos de origem

- [Oh My Zsh](https://github.com/ohmyzsh/ohmyzsh)
- [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions)
- [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting)
- [Neovim](https://github.com/neovim/neovim/releases/tag/v0.11.6)
- [Tree-sitter](https://github.com/tree-sitter/tree-sitter/releases/tag/v0.26.12)
- [LazyVim](https://www.lazyvim.org/installation)
- [TPM](https://github.com/tmux-plugins/tpm)
