# Hermes Agent · atalhos de operação
# Rode a partir da pasta do projeto, como usuário hermes.
#   make help   -> lista tudo

.DEFAULT_GOAL := help
.PHONY: help pull up down restart ps logs logs-dash status setup wizard-model wizard-gateway chat tui doctor shell config sessions update backup soul

help: ## Lista os comandos disponíveis
	@grep -hE '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) \
	  | awk 'BEGIN{FS=":.*?## "};{printf "  \033[36m%-16s\033[0m %s\n",$$1,$$2}'

##@ Containers
pull: ## Baixa a última imagem oficial
	docker compose pull

up: ## Sobe os containers em background
	docker compose up -d

down: ## Para tudo (os dados em ~/.hermes ficam intactos)
	docker compose down

restart: ## Reinicia — use sempre que mexer no config.yaml
	docker compose restart

ps: ## Mostra o estado dos containers
	docker compose ps

logs: ## Log do gateway em tempo real (Ctrl+C sai sem derrubar)
	docker compose logs -f hermes

logs-dash: ## Log do dashboard em tempo real
	docker compose logs -f dashboard

update: ## Atualiza para a última imagem e sobe de novo
	docker compose pull && docker compose up -d

##@ Agente (dentro do container)
setup: ## Wizard completo — provider, modelo, Telegram, tools
	docker exec -it hermes uv run hermes setup

wizard-model: ## Só a seção de modelo do wizard
	docker exec -it hermes uv run hermes setup model

wizard-gateway: ## Só a seção de canais (Telegram, Slack...)
	docker exec -it hermes uv run hermes setup gateway

status: ## Status do gateway, modelos, canais e skills
	docker exec -it hermes uv run hermes status

doctor: ## Diagnóstico completo do sistema
	docker exec -it hermes uv run hermes doctor

chat: ## Chat interativo no terminal (bom para testar o SOUL.md)
	docker exec -it hermes uv run hermes chat

tui: ## Interface visual no terminal
	docker exec -it hermes uv run hermes --tui

config: ## Edita o config.yaml dentro do container
	docker exec -it hermes uv run hermes config edit

sessions: ## Lista as sessões de conversa
	docker exec -it hermes uv run hermes sessions list

shell: ## Abre um bash dentro do container
	docker exec -it hermes bash

##@ Dados
soul: ## Instala o SOUL.md de exemplo (não sobrescreve o existente)
	@test -f $(HOME)/.hermes/SOUL.md \
	  && echo "SOUL.md já existe — editando o atual" \
	  || cp SOUL.md.example $(HOME)/.hermes/SOUL.md; \
	$${EDITOR:-nano} $(HOME)/.hermes/SOUL.md

backup: ## Gera um .tar.gz de ~/.hermes na home
	@f=$(HOME)/hermes-backup-$$(date +%Y%m%d-%H%M%S).tar.gz; \
	tar czf $$f -C $(HOME) .hermes && echo "backup: $$f"
