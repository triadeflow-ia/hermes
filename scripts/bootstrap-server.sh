#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────
# Hermes · Etapa 1 de 2 — preparo do servidor
#
# Roda como ROOT, uma única vez, num VPS Ubuntu 22.04/24.04 recém-criado.
# Instala Docker, cria o usuário não-root `hermes` e o coloca no grupo docker.
#
#   ssh root@SEU_IP
#   bash bootstrap-server.sh
#
# Depois disso, continue com scripts/install.sh como usuário hermes.
# ─────────────────────────────────────────────────────────────────────────
set -euo pipefail

HERMES_USER="${HERMES_USER:-hermes}"

say()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m  ✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ! %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Rode como root:  sudo bash $0"

# ─── 1. Sistema ──────────────────────────────────────────────────────────
say "Atualizando índice de pacotes"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
ok "índice atualizado"

# ─── 2. Docker ───────────────────────────────────────────────────────────
if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
  ok "Docker + compose v2 já instalados ($(docker --version))"
else
  say "Instalando Docker e o plugin compose v2"
  apt-get install -y -qq docker.io docker-compose-v2
  ok "Docker instalado"
fi

systemctl enable --now docker >/dev/null 2>&1 || warn "systemctl indisponível (container?) — siga mesmo assim"

say "Testando o Docker"
if docker run --rm hello-world >/dev/null 2>&1; then
  ok "Docker respondendo"
else
  die "Docker não executou hello-world. Verifique: systemctl status docker"
fi

# ─── 3. Usuário não-root ─────────────────────────────────────────────────
# A imagem oficial da Nous Research recusa rodar como root por padrão.
if id "$HERMES_USER" >/dev/null 2>&1; then
  ok "usuário '$HERMES_USER' já existe"
else
  say "Criando o usuário '$HERMES_USER'"
  adduser --disabled-password --gecos "" "$HERMES_USER"
  warn "Defina agora a senha de '$HERMES_USER' (você vai usá-la no SSH tunnel):"
  passwd "$HERMES_USER"
  ok "usuário criado"
fi

say "Concedendo sudo e acesso ao Docker"
usermod -aG sudo,docker "$HERMES_USER"
ok "'$HERMES_USER' está nos grupos sudo e docker"

# ─── 4. Diretórios ───────────────────────────────────────────────────────
HOME_DIR="$(getent passwd "$HERMES_USER" | cut -d: -f6)"
say "Criando as pastas do projeto em $HOME_DIR"
install -d -o "$HERMES_USER" -g "$HERMES_USER" -m 755 "$HOME_DIR/hermes" "$HOME_DIR/.hermes"
ok "$HOME_DIR/hermes (compose) e $HOME_DIR/.hermes (dados persistentes)"

# ─── 5. Resumo ───────────────────────────────────────────────────────────
UID_N="$(id -u "$HERMES_USER")"; GID_N="$(id -g "$HERMES_USER")"
cat <<SUMMARY

┌───────────────────────────────────────────────────────────────┐
│  Servidor pronto.                                             │
└───────────────────────────────────────────────────────────────┘

  usuário : $HERMES_USER   (UID=$UID_N  GID=$GID_N)
  docker  : $(docker --version)
  dados   : $HOME_DIR/.hermes

  Anote UID=$UID_N e GID=$GID_N — vão no .env do próximo passo.

  Próximo:
    su - $HERMES_USER
    git clone https://github.com/triadeflow-ia/hermes.git ~/hermes
    cd ~/hermes && bash scripts/install.sh

SUMMARY
