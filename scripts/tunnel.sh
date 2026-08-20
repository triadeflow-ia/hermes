#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────
# Hermes · SSH tunnel para o dashboard
#
# Roda na SUA máquina (Mac/Linux/WSL2) — NUNCA dentro do servidor.
# Liga localhost:9119 da sua máquina ao localhost:9119 do VPS.
#
#   bash scripts/tunnel.sh SEU_IP
#   bash scripts/tunnel.sh SEU_IP hermes 9119
#
# Deixe esta janela aberta e parada. Fechou = perdeu o dashboard
# (mas o Hermes continua rodando no servidor).
# ─────────────────────────────────────────────────────────────────────────
set -euo pipefail

HOST="${1:-}"
USER_NAME="${2:-hermes}"
PORT="${3:-9119}"

if [ -z "$HOST" ]; then
  echo "uso: bash $0 <IP_DO_VPS> [usuario] [porta]" >&2
  echo "ex.: bash $0 203.0.113.10 hermes 9119" >&2
  exit 1
fi

# Se você rodar isto DENTRO do servidor, o SSH falha com
# "bind: Address already in use" — porque a porta já pertence ao dashboard.
# Sinal claro de que estamos no servidor: o container do dashboard roda aqui.
if [ -S /var/run/docker.sock ] && docker ps --filter name=hermes-dashboard --format '{{.Names}}' 2>/dev/null | grep -q hermes-dashboard; then
  echo "⚠  O container hermes-dashboard está rodando NESTA máquina." >&2
  echo "   Ou seja: você está dentro do servidor, e o túnel roda na sua máquina local." >&2
  echo "   Saia com 'exit' e rode este script no seu Mac/Linux." >&2
  exit 1
fi

# Túnel preso de uma sessão anterior ocupa a porta. Avisa em vez de falhar seco.
if command -v lsof >/dev/null 2>&1 && lsof -i ":$PORT" -sTCP:LISTEN -t >/dev/null 2>&1; then
  echo "⚠  A porta $PORT já está em uso nesta máquina (túnel antigo?)."
  echo "   Para liberar:  lsof -ti:$PORT | xargs kill -9"
  exit 1
fi

echo "Abrindo túnel  localhost:$PORT  ->  $USER_NAME@$HOST:127.0.0.1:$PORT"
echo "Depois de conectar, acesse:  http://localhost:$PORT"
echo "Deixe esta janela aberta. Ctrl+C encerra o túnel."
echo

# -N: não executa comando remoto (só encaminha)
# ServerAlive*: derruba túneis zumbis quando a rede cai
exec ssh -N \
  -o ServerAliveInterval=30 \
  -o ServerAliveCountMax=3 \
  -o ExitOnForwardFailure=yes \
  -L "${PORT}:127.0.0.1:${PORT}" \
  "${USER_NAME}@${HOST}"
