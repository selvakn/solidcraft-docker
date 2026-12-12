# SolidCraft in Docker — common tasks. Run `make` or `make help` for the list.
SHELL := /bin/bash
COMPOSE := docker compose
NAME := solidcraft
EXEC := docker exec -u cad -w /home/cad/designs $(NAME)

.DEFAULT_GOAL := help
.PHONY: help env build up down restart rebuild logs ps status shell root-shell \
        vnc gpu version mcp-test screenshot export clean

help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "} {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

env: ## Create .env from .env.example (if missing) with your UID/GID
	@if [ ! -f .env ]; then \
		sed -e "s/^UID=.*/UID=$$(id -u)/" -e "s/^GID=.*/GID=$$(id -g)/" .env.example > .env; \
		echo "created .env"; else echo ".env already exists"; fi

build: env ## Build the image
	$(COMPOSE) build

up: env ## Start the container (builds if needed)
	@mkdir -p data config state
	$(COMPOSE) up -d
	@echo "noVNC: http://localhost:6080/   VNC: localhost:5900"

down: ## Stop and remove the container
	$(COMPOSE) down

restart: ## Restart the container
	$(COMPOSE) restart

rebuild: env ## Rebuild the image and recreate the container
	@mkdir -p data config state
	$(COMPOSE) up -d --build --force-recreate

logs: ## Follow container logs
	$(COMPOSE) logs -f --tail 100

status: ## Show container status and whether the control channel is up
	@$(COMPOSE) ps
	@docker exec $(NAME) ss -ltn 2>/dev/null | grep -q ':7878' \
		&& echo "control channel: listening on 7878" \
		|| echo "control channel: not listening"

ps: status ## Alias for status

shell: ## Open a shell in the container as cad
	docker exec -it -u cad -w /home/cad/designs $(NAME) bash

root-shell: ## Open a root shell in the container
	docker exec -it $(NAME) bash

vnc: ## Open noVNC in your browser
	@xdg-open http://localhost:6080/ >/dev/null 2>&1 || echo "open http://localhost:6080/"

gpu: ## Show the renderer solidcraft-cli would use
	$(EXEC) solidcraft-cli gpu

version: ## Show the installed SolidCraft version
	$(EXEC) solidcraft-cli --version

mcp-test: ## Check that the MCP server (from .mcp.json) connects to the running app
	@CMD=$$(python3 -c "import json;a=json.load(open('.mcp.json'))['mcpServers']['solidcraft'];print(' '.join([a['command']]+a['args']))"); \
	printf '%s\n' \
	  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"make","version":"1"}}}' \
	  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
	  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
	| { cat; sleep 4; } | timeout 15 $$CMD 2>/dev/null \
	| python3 -c "import sys,json; r=[json.loads(l) for l in sys.stdin if l.strip()]; t=[x for x in r if x.get('id')==2]; \
	  print('MCP OK:', len(t[0]['result']['tools']), 'tools') if t else sys.exit('MCP FAILED')"

screenshot: ## Save a screenshot of the VNC desktop to ./data/screenshot.png
	@docker exec $(NAME) sh -c 'DISPLAY=:1 xwd -root -silent | xwdtopnm 2>/dev/null | pnmtopng > /home/cad/designs/screenshot.png && chown cad:cad /home/cad/designs/screenshot.png'
	@echo "saved data/screenshot.png"

# Print export: rebuild a saved design headless and write 3MF + STL next to it in ./data.
# Reads data/$(DESIGN).json (plain-text save, git friendly), or data/$(DESIGN).sc if there is no .json.
#   make export                                   -> data/16_A_socket_box.3mf, .stl
#   make export DESIGN=other                      -> data/other.3mf, .stl
#   make export PARAMS="gland_z=30 clr=0.3"       -> override parameters for this export only (the design is untouched)
DESIGN ?= 16_A_socket_box
FORMATS ?= 3mf stl
QUALITY ?= fine
PARAMS ?=
DESIGN_FILE = $(firstword $(wildcard data/$(DESIGN).json data/$(DESIGN).sc))
export: ## Export data/$(DESIGN).json|.sc for 3D printing (3MF + STL in ./data)
	@test -n "$(DESIGN_FILE)" || { echo "no data/$(DESIGN).json or data/$(DESIGN).sc"; exit 1; }
	$(EXEC) solidcraft-cli run --in $(notdir $(DESIGN_FILE)) --quiet --quality $(QUALITY) \
		$(foreach p,$(PARAMS),--param $(p)) \
		$(foreach f,$(FORMATS),--out $(DESIGN).$(f))
	@ls -l $(foreach f,$(FORMATS),data/$(DESIGN).$(f))

clean: ## Remove the container and image (keeps data/, config/, state/)
	$(COMPOSE) down --rmi local
