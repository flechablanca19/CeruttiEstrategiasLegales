# CEL V1 · Entorno de IA local y agentes

![Arquitectura CEL V1](docs/assets/arquitectura.svg)

**CEL V1** es un entorno reproducible basado en Docker para ejecutar una interfaz de IA
(OpenWebUI) con modelos locales (Ollama) y remotos (OpenRouter), protegida con 2FA (Authelia)
detrás de un proxy inverso con TLS (Nginx). Incluye una base de conocimiento vectorial local
en SQLite y una arquitectura de agentes coordinada por un **Administrador Principal**.

## Servicios y puertos

| Servicio | Imagen | Puerto host → contenedor | URL |
|---|---|---|---|
| `openwebui` | `ghcr.io/open-webui/open-webui:main` | `127.0.0.1:9300 → 8080` (solo localhost) | https://127.0.0.1:9443 (vía Nginx) |
| `ollama` | `ollama/ollama:latest` | `9143 → 11434` | http://localhost:9143 |
| `authelia` | `authelia/authelia:latest` | `127.0.0.1:9091 → 9091` | http://127.0.0.1:9091 |
| `nginx-proxy` | `nginx:alpine` | `9080 → 80` (redirect), `9443 → 443` (SSL) | https://127.0.0.1:9443 |

## Login de OpenWebUI (Authelia 2FA)

1. El navegador entra por **https://127.0.0.1:9443** (Nginx con TLS).
2. Nginx valida la sesión contra Authelia (`auth_request` → `/api/authz/forward-auth`).
3. Sin sesión, redirige al portal de Authelia (**http://127.0.0.1:9091**): usuario `soporte` / contraseña `soporte` (dev) + TOTP.
4. Con sesión válida, Nginx inyecta `Remote-User`, `Remote-Email`, `Remote-Name` y `Remote-Groups`.
5. OpenWebUI confía en esos headers y hace **auto-login** (sin pedir un segundo usuario/contraseña).

> La contraseña de desarrollo y los secretos de Authelia deben cambiarse antes de exponer
> el entorno (ver [`docs/seguridad.md`](docs/seguridad.md)).

## Logging

- Cada contenedor usa `json-file` con rotación (`10 MB`, 3 archivos).
- OpenWebUI emite logs con `GLOBAL_LOG_LEVEL=INFO`.
- Consulta:

```bash
docker compose logs -f openwebui
docker compose logs -f authelia
docker compose logs -f nginx-proxy
docker compose logs -f ollama
```

## Inicio rápido

```bash
# 1. Configurar variables de entorno (revisar y poner API key si corresponde)
cp .env.example .env
chmod 600 .env
$EDITOR .env

# 2. Inicializar submódulo agency-agents
git submodule update --init --recursive

# 3. Instalación completa (certificados, docker compose, modelos, DB, cron)
./scripts/setup_all.sh
```

Pasos manuales equivalentes:

```bash
./scripts/generate_ssl.sh                 # certificado autofirmado en ssl/
docker compose up -d                      # levantar servicios
python3 scripts/ingestar_docs.py          # crear/actualizar base vectorial
./scripts/backup_db.sh                    # probar backup manual
```

## Estructura del repositorio

```text
CELV1/
├── README.md                  # esta portada
├── AGENTS.md                  # reglas y jerarquía de agentes
├── docker-compose.yml         # OpenWebUI + Ollama + Authelia + Nginx
├── .env.example               # plantilla de variables (sin secretos)
├── .gitmodules                # submódulo agency-agents
├── agents/
│   ├── README.md
│   └── profiles/              # 5 perfiles propios (administrador, investigación, ...)
├── agency-agents/             # submódulo: biblioteca de especialistas (MIT)
├── authelia/config/           # configuration.yml + users.yml
├── nginx/default.conf         # proxy inverso + TLS + ForwardAuth
├── ssl/                       # certificados locales (ignorados por Git)
├── scripts/
│   ├── setup_all.sh           # instalación/configuración idempotente
│   ├── backup_db.sh           # backup SQLite comprimido + retención
│   ├── ingestar_docs.py       # ingesta multimodal + embeddings
│   └── generate_ssl.sh        # certificado autofirmado de desarrollo
├── biblioteca/                # corpus general para RAG
├── expedientes/               # casos de trabajo (ignorado por Git)
├── basededatos/               # documentos.db (ignorado por Git)
├── backups/                   # respaldos comprimidos (ignorado por Git)
└── docs/                      # documentación extendida y diagramas
```

## Documentación

- [`docs/README.md`](docs/README.md) — índice de documentación
- [`docs/arquitectura.md`](docs/arquitectura.md) — servicios, redes, login y flujo de datos
- [`docs/instalacion.md`](docs/instalacion.md) — instalación y puesta en marcha
- [`docs/operacion.md`](docs/operacion.md) — ingesta, backups, logs y mantenimiento
- [`docs/agentes.md`](docs/agentes.md) — arquitectura de agentes y perfiles
- [`docs/seguridad.md`](docs/seguridad.md) — secretos, TLS, 2FA y buenas prácticas
- [`AGENTS.md`](AGENTS.md) — reglas obligatorias de coordinación

## Seguridad

- `.env` **no se versiona**: contiene `OPENROUTER_API_KEY` y configuración local.
- Credenciales de desarrollo de Authelia: usuario `soporte` / contraseña `soporte`
  (**cambiar antes de exponer el servicio**; ver `docs/seguridad.md`).
- Los certificados de `ssl/` son autofirmados y están ignorados por Git.
- Si alguna credencial se compartió o quedó expuesta en texto plano, **rotarla**.

## Estado del proyecto

Repositorio en ordenamiento activo. Los cambios pendientes se dejan en el working tree
para revisión antes de commitear.
