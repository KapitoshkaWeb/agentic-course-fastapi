#!/bin/bash
# Проверяет, что контейнер получает права для файрвола, запускает его и имеет заданные имена.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import json, re, sys
d = json.load(open('.devcontainer/devcontainer.json'))
c = open('docker-compose.yml').read()
checks = [
    ('devcontainer.json использует docker-compose.yml', d.get('dockerComposeFile') == '../docker-compose.yml'),
    ('cap_add: NET_ADMIN, NET_RAW', all(re.search(rf'^\s+- {x}$', c, re.M) for x in ('NET_ADMIN', 'NET_RAW'))),
    ('postStartCommand запускает init-firewall.sh', 'init-firewall.sh' in d.get('postStartCommand', '')),
    ('команда контейнера запускает init-firewall.sh', bool(re.search(r'^\s+command:.*init-firewall\.sh', c, re.M))),
    ('имя образа agentic-course-fastapi:dev', 'image: agentic-course-fastapi:dev' in c),
    ('имя контейнера agentic-course-fastapi', 'container_name: agentic-course-fastapi' in c),
]
for name, ok in checks:
    print(('OK: ' if ok else 'FAIL: ') + name)
sys.exit(not all(ok for _, ok in checks))
PY
