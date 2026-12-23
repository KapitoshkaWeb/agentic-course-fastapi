.PHONY: help verify verify-syntax verify-config verify-container test lint up shell down

help:
	@echo "В контейнере:"
	@echo "  make verify   все проверки урока 3.9"
	@echo "  make test     pytest"
	@echo "  make lint     ruff и mypy"
	@echo "Без VS Code, на хосте с make:"
	@echo "  make up / make shell / make down"

verify: verify-syntax verify-config verify-container
	@echo ""
	@echo "=== Verify завершено ==="

verify-syntax:
	@echo "=== Синтаксис ==="
	@for f in .claude/settings.json .devcontainer/devcontainer.json; do \
		python3 -m json.tool < $$f > /dev/null || exit 1; echo "OK: $$f"; done
	@for f in .devcontainer/*.sh tests/*.sh leak.sh build.sh; do bash -n $$f || exit 1; done; echo "OK: bash-скрипты"

verify-config:
	@echo ""
	@echo "=== Конфиг ==="
	@bash tests/validate-devcontainer.sh
	@bash tests/validate-whitelist.sh
	@bash tests/sandbox-leak.test.sh

verify-container:
	@echo ""
	@if [ -f /.dockerenv ]; then \
		echo "=== Файрвол ===" && bash tests/firewall.test.sh && \
		echo "" && echo "=== Git ===" && bash tests/git-no-push.test.sh; \
	else echo "SKIP: файрвол и git проверяются только внутри контейнера"; fi

test:
	@pytest

lint:
	@ruff check . && mypy

up:
	docker compose up -d --build
	docker compose exec claude bash .devcontainer/post-create.sh

shell:
	docker compose exec claude bash

down:
	docker compose down
