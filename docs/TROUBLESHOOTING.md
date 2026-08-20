# Troubleshooting

Erros recorrentes na instalação do Hermes — diagnóstico curto, correção direta.

---

## `connection reset by peer` no curl do dashboard

**Causa.** O dashboard está escutando no `127.0.0.1` interno do container, então
o port mapping do Docker chega por outra interface e não encontra ninguém.

**Correção.** Confirme que o `command` do serviço `dashboard` no
`docker-compose.yml` tem a flag `--host 0.0.0.0`:

```bash
grep -A1 'dashboard --insecure' docker-compose.yml
docker compose up -d
```

---

## `bind [127.0.0.1]:9119: Address already in use` no túnel SSH

**Causa.** Quase sempre é o túnel sendo aberto de *dentro* do servidor, onde a
porta 9119 já pertence ao dashboard. O túnel roda na **sua máquina local**.

```bash
# saia do servidor até voltar ao prompt da sua máquina
exit

# se ainda assim reclamar, mate um túnel preso de sessão anterior
lsof -ti:9119 | xargs kill -9

# e abra de novo
bash scripts/tunnel.sh SEU_IP
```

---

## `permission denied` em `/opt/data/config.yaml`

**Causa.** O gateway roda como usuário não-root, mas o `config.yaml` foi criado
com permissão restrita (só root lê).

```bash
docker exec hermes chmod 644 /opt/data/config.yaml
docker compose restart
```

**Prevenção.** Confira que o `HERMES_UID`/`HERMES_GID` do `.env` batem com o
usuário dono de `~/.hermes` no host:

```bash
id -u && id -g          # o que sua conta é
stat -c '%u %g' ~/.hermes   # de quem os dados são
grep HERMES_ .env       # o que o compose está passando
```

Se divergirem, corrija o `.env` e rode `docker compose up -d`.

---

## `hermes: command not found` dentro do container

**Causa.** O binário não está no `PATH` global — vive no virtualenv gerenciado
pelo `uv`.

**Correção.** Sempre invoque com `uv run` na frente:

```bash
uv run hermes status
uv run hermes chat
uv run hermes doctor
```

Os alvos do `Makefile` já fazem isso por você (`make status`, `make chat`...).

---

## Wizard travado e `Ctrl+C` não responde

Tente nesta ordem:

1. `Ctrl + \` — mata o processo na hora.
2. Digite `Keep current` + Enter em cada tela até o wizard terminar.
3. Plano nuclear — abra outra aba SSH e mate o processo de fora:

```bash
ssh hermes@SEU_IP
docker exec hermes pkill -9 -f "hermes setup"
```

---

## Bot do Telegram não responde

```bash
docker compose logs --tail 100 hermes | grep -i telegram
docker exec hermes cat /opt/data/.env | grep -i telegram
docker exec hermes cat /opt/data/config.yaml | grep -i allowed
```

Causas comuns, em ordem de frequência:

- Seu User ID ficou **fora da allowlist** (ou a allowlist ficou vazia).
- Token colado incompleto — precisa ser o token inteiro, `123456789:AAH...`.
- O gateway não foi reiniciado depois de salvar a config → `make restart`.
- API key do provider vencida ou sem crédito.

Múltiplos usuários: separe por vírgula **sem espaço** — `123,456,789`.

---

## Dashboard mostra `GATEWAY STATUS: STOPPED` depois de já ter funcionado

```bash
docker compose ps                  # os containers ainda estão UP?
curl -I http://127.0.0.1:9119      # o servidor responde? (405 = vivo)
docker compose logs --tail 50 hermes
docker compose restart
```

Antes de rodar o wizard, `STOPPED` é o estado normal — o gateway só sobe depois
que provider, modelo e canais estiverem configurados.

---

## O `curl` retorna 405 — isso é erro?

Não. `curl -I` manda um `HEAD`, e o endpoint raiz só aceita `GET`. O `405 Method
Not Allowed` confirma que o servidor está vivo e respondendo HTTP. O navegador,
que faz `GET`, abre normalmente.

Para ver um `200`:

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:9119
```

---

## `docker ps` dá `permission denied`

Sua conta entrou no grupo `docker`, mas a sessão atual ainda carrega os grupos
antigos. Basta reabrir a sessão:

```bash
exit
su - hermes
docker ps
```

---

## Onde ficam as coisas

| O quê | Caminho |
|---|---|
| `docker-compose.yml` e scripts | `~/hermes/` |
| Dados persistentes do agente | `~/.hermes/` |
| Persona | `~/.hermes/SOUL.md` |
| Config (~33 seções) | `~/.hermes/config.yaml` |
| API keys e tokens | `~/.hermes/.env` |
| Os mesmos dados, vistos de dentro do container | `/opt/data/` |

Apagar os containers (`docker compose down`) **não** apaga `~/.hermes`.
