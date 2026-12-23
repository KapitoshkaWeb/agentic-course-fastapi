# Образ agentic-course-fastapi:dev. Основа: стартер курса 3.9-starters/python-fastapi.
FROM python:3.12-slim-bookworm

ARG TZ=Europe/Kyiv
ARG CLAUDE_CODE_VERSION=stable
ENV TZ=$TZ

# make/jq/git, файрвол (iptables, ipset), песочница Claude Code (bubblewrap, socat, ripgrep)
RUN apt-get update && apt-get install -y --no-install-recommends \
      make jq git curl ca-certificates sudo less vim procps \
      iptables ipset bubblewrap socat ripgrep \
    && rm -rf /var/lib/apt/lists/*

# Пользователь без root; sudo только для файрвола
RUN groupadd --gid 1000 python \
    && useradd --uid 1000 --gid python --shell /bin/bash --create-home python \
    && printf '%s\n' \
       "python ALL=(root) NOPASSWD: /usr/local/bin/init-firewall.sh" \
       "python ALL=(root) NOPASSWD: /usr/sbin/iptables -L*, /usr/sbin/ip6tables -L*" \
       > /etc/sudoers.d/python-firewall \
    && chmod 0440 /etc/sudoers.d/python-firewall

COPY init-firewall.sh /usr/local/bin/init-firewall.sh
RUN chmod 0755 /usr/local/bin/init-firewall.sh

# Git: коммит работает, push нет.
# safe.directory: папка смонтирована с Windows, владелец другой.
# pushInsteadOf: git push сразу падает с понятным именем вместо ожидания таймаута.
RUN git config --system --add safe.directory /workspace \
    && git config --system core.quotepath false \
    && git config --system url."push-only-from-windows://".pushInsteadOf "https://" \
    && git config --system --add url."push-only-from-windows://".pushInsteadOf "git@"
# VS Code пробрасывает в контейнер логин GitHub с Windows через credential.helper.
# Пустое значение, заданное последним, сбрасывает все такие helper'ы.
ENV GIT_CONFIG_COUNT=1 \
    GIT_CONFIG_KEY_0=credential.helper \
    GIT_CONFIG_VALUE_0="" \
    GIT_TERMINAL_PROMPT=0

# Каталоги под тома (логин Claude Code, история bash) должны принадлежать python
RUN mkdir -p /home/python/.claude /commandhistory \
    && chown -R python:python /home/python/.claude /commandhistory

USER python
ENV PATH=/home/python/.venv/bin:/home/python/.local/bin:$PATH

# Claude Code: нативный установщик, канал stable
RUN echo "${CLAUDE_CODE_VERSION}" | grep -qE '^(latest|stable|[0-9][0-9a-zA-Z._-]*)$' \
    && curl -fsSL https://claude.ai/install.sh | bash -s -- "${CLAUDE_CODE_VERSION}" \
    && /home/python/.local/bin/claude --version

# Виртуальное окружение; зависимости проекта ставит post-create.sh
RUN python3 -m venv /home/python/.venv

RUN echo 'export HISTFILE=/commandhistory/.bash_history; export PROMPT_COMMAND="history -a"' >> /home/python/.bashrc

WORKDIR /workspace
