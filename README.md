# agentic-course-fastapi

Учебный проект курса Agentic Engineering 3.0: Python 3.12, FastAPI и Claude Code в изолированном контейнере.

## Запуск

1. Запустить Docker Desktop.
2. Открыть папку в VS Code → `F1` → **Dev Containers: Reopen in Container**.
3. В терминале контейнера: `make verify`, затем `claude`.

После свежего клона сначала: `cp env.example .env`.

| Команда | Что делает |
|---|---|
| `make verify` | проверяет конфиг, файрвол и запрет push |
| `make test` | тесты |
| `make lint` | ruff и mypy |
| `uvicorn main:app --app-dir src --reload` | запускает приложение на порту 8000 |

## Git

Коммитить можно из контейнера и с Windows. `push`, `pull` и `fetch` работают **только с Windows**: GitHub закрыт файрволом контейнера.

## Защита

- `.claude/settings.json`: запреты на секреты и опасные команды, песочница для команд Claude.
- `.devcontainer/init-firewall.sh`: наружу открыты только домены из белого списка.
- Новый домен добавлять в оба файла, затем **Rebuild Container**.

## Если не работает

- Контейнер сразу остановился: `docker logs agentic-course-fastapi`.
- Разрешённый сайт перестал открываться: `sudo /usr/local/bin/init-firewall.sh`.

