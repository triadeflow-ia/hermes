#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────
# Hermes · Etapa 2 de 2 — subir os containers
#
# Roda como o usuário `hermes` (NÃO como root), a partir da pasta do repo.
# Gera o .env com o UID/GID corretos, baixa a imagem, sobe tudo e valida.
#
#   su - hermes
#   cd ~/hermes && bash scripts/install.sh
# ─────────────────────────────────────────────────────────────────────────
set -euo pipefail

cd "$(dirname "$0")/.."

say()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m  ✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ! %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

# ─── 0. Checagens ────────────────────────────────────────────────────────
[ "$(id -u)" -ne 0 ] || die "Não rode como root. Faça: su - hermes && cd ~/hermes && bash scripts/install.sh"
command -v docker >/dev/null 2>&1 || die "Docker ausente. Rode antes, como root: bash scripts/bootstrap-server.sh"
docker compose version >/dev/null 2>&1 || die "Plugin 'docker compose' v2 ausente. Instale: sudo apt install -y docker-compose-v2"
docker ps >/dev/null 2>&1 || die "Sem permissão no Docker. Você está no grupo 'docker'? Deslogue e logue de novo (su - $USER)."
ok "docker acessível sem sudo"

# ─── 1. .env ─────────────────────────────────────────────────────────────
if [ -f .env ]; then
  ok ".env já existe — mantendo o seu"
else
  say "Gerando .env com o UID/GID desta conta"
  cp .env.example .env
  sed -i "s|^HERMES_UID=.*|HERMES_UID=$(id -u)|" .env
  sed -i "s|^HERMES_GID=.*|HERMES_GID=$(id -g)|" .env
  sed -i "s|^HERMES_DATA=.*|HERMES_DATA=$HOME/.hermes|" .env
  ok ".env criado (UID=$(id -u) GID=$(id -g) DATA=$HOME/.hermes)"
fi

# ─── 2. Pasta de dados ───────────────────────────────────────────────────
DATA_DIR="$(grep -E '^HERMES_DATA=' .env | cut -d= -f2- || true)"
DATA_DIR="${DATA_DIR:-$HOME/.hermes}"
mkdir -p "$DATA_DIR"
ok "dados persistentes em $DATA_DIR"

# ─── 3. Imagem ───────────────────────────────────────────────────────────
# ~1 GB. Baixar antes evita timeout na primeira subida.
say "Baixando a imagem oficial (pode levar 1-3 min)"
docker compose pull
ok "imagem em cache"

# ─── 4. Subir ────────────────────────────────────────────────────────────
say "Subindo os containers"
docker compose up -d
docker compose ps

# ─── 5. Validar ──────────────────────────────────────────────────────────
# O dashboard leva alguns segundos para aceitar conexões.
say "Aguardando o dashboard responder"
PORT="$(grep -E '^DASHBOARD_PORT=' .env | cut -d= -f2- || echo 9119)"
PORT="${PORT:-9119}"
CODE=""
for _ in $(seq 1 30); do
  CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 "http://127.0.0.1:${PORT}" || true)"
  # 405 = servidor vivo (curl -I manda HEAD; o root só aceita GET). 200 também serve.
  case "$CODE" in
    200|405) break ;;
  esac
  sleep 2
done

case "$CODE" in
  200|405)
    ok "dashboard respondendo HTTP $CODE em 127.0.0.1:${PORT}"
    [ "$CODE" = "405" ] && echo "     (405 é esperado — vitória disfarçada, o navegador usa GET)"
    ;;
  *)
    warn "dashboard não respondeu (código '${CODE:-nenhum}')"
    echo "     Diagnóstico:  docker compose logs --tail 50 dashboard"
    echo "     Veja também:  docs/TROUBLESHOOTING.md"
    ;;
esac

# ─── 6. Próximos passos ──────────────────────────────────────────────────
cat <<NEXT

┌───────────────────────────────────────────────────────────────┐
│  Containers no ar. Falta configurar o agente.                 │
└───────────────────────────────────────────────────────────────┘

  1) Abra o túnel SSH — na SUA máquina, em outro terminal:
       ssh -L ${PORT}:127.0.0.1:${PORT} $USER@SEU_IP
     e acesse  http://localhost:${PORT}
     ("GATEWAY STATUS: STOPPED" é normal antes do wizard.)

  2) Rode o wizard — aqui no servidor:
       make setup
     (ou: docker exec -it hermes bash  ->  uv run hermes setup)

     Tenha em mãos:
       · API key   (sk-ant-... da Anthropic  ou  sk-or-... do OpenRouter)
       · Bot token do Telegram  (@BotFather -> /newbot)
       · Seu User ID do Telegram (@userinfobot -> /start)
         NUNCA deixe a allowlist vazia.

  3) Aplique e valide:
       make restart && make logs

  Referência dos comandos:  make help

NEXT
