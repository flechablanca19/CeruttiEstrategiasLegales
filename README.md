# CEL V1 · Entorno de IA Local

![Arquitectura CEL V1](docs/assets/arquitectura.svg)

**CEL V1** es un entorno reproducible basado en Docker para ejecutar una interfaz de IA
(OpenWebUI) con proveedores remotos **OpenRouter** y **FreeLLMAPI** (sin modelos locales),
protegida con 2FA (Authelia)
bajo una arquitectura de agentes coordinada por un **Administrador Principal**.

## 🎯 Filosofía "HTTP Local, Sin HTTPS"

Este entorno está diseñado para funcionar **100% en HTTP local**, sin certificados TLS ni advertencias de navegador.

- **Acceso**: `http://127.0.0.1:9080` (OpenWebUI) y `http://127.0.0.1:9091` (Authelia)
- **Sin TLS**: Todo el tráfico viaja en claro en localhost; solo para uso en máquina local
- **2FA/TOTP**: Login con usuario `soporte`/`soporte` + código de 6 dígitos
- **Modelos**: OpenRouter (`moonshotai/kimi-k3.2-flash` por defecto) + FreeLLMAPI (`auto` y catálogo gratuito)

## 📋 Índice de Documentación

| Documento | Contenido |
|---|---|
| [`arquitectura.md`](docs/arquitectura.md) | Servicios, puertos, redes, volúmenes, login y flujo de datos |
| [`instalacion.md`](docs/instalacion.md) | Requisitos, puesta en marcha, modelos y verificación |
| [`operacion.md`](docs/operacion.md) | Ingesta RAG, backups, cron, logs y solución de problemas |
| [`seguridad.md`](docs/seguridad.md) | Gestión de secretos, 2FA, TLS opcional y checklist de producción |
| [`agentes.md`](docs/agentes.md) | Jerarquía de agentes, perfiles y flujo de coordinación |

## 🛠️ Servicios y Puertos

| Servicio | Imagen | Puerto host → contenedor | URL |
|---|---|---|---|
| `openwebui` | `ghcr.io/open-webui/open-webui:main` | `127.0.0.1:9300 → 8080` (solo localhost) | `http://127.0.0.1:9080` (vía Nginx) |
| `freellmapi` | `ghcr.io/tashfeenahmed/freellmapi:latest` | `127.0.0.1:3001 → 3001` (solo localhost) | `http://127.0.0.1:3001` |
| `authelia` | `authelia/authelia:latest` | interno `9091`; portal vía Nginx `127.0.0.1:9091 → 8080` | `http://127.0.0.1:9091` |
| `nginx-proxy` | `nginx:alpine` | `127.0.0.1:9080→80` (OpenWebUI), `127.0.0.1:9091→8080` (Authelia) | — |

### Flujo de Login (Authelia 2FA + OpenWebUI)

```text
Navegador → http://127.0.0.1:9080 (Nginx)
                │
                ├─ auth_request /auth ──▶ Authelia :9091 /api/authz/auth-request
                │                              │
                │                        sin sesión → 401
                │                              ▼
                │                    302 a http://127.0.0.1:9091/
                │                    (portal HTTP: usuario/clave + TOTP)
                │                              │
                ▼                        sesión válida
        proxy_pass a openwebui:8080 ◀── headers Remote-User/Email/Name/Groups
                │
                ▼
        OpenWebUI auto-login (trusted headers)
```

## 📦 Estructura del Repositorio

```
CELV1/
├── .env                 # Variables de entorno (OPENROUTER_API_KEY, etc.)
├── .env.example         # Plantilla de variables (sin secretos)
├── .gitignore           # Patrones de ignorado
├── AGENTS.md            # Reglas y jerarquía de agentes
├── Dockerfile           # (opcional)
├── docker-compose.yml   # OpenWebUI + FreeLLMAPI + Authelia + Nginx
├── .gitmodules          # Submódulos (agency-agents, markitdown)
├── AGENTS.md            # Jerarquía de agentes
├── README.md            # Esta portada
├──LICENSE               # Licencia MIT
├── nginx/default.conf   # Proxy inverso HTTP local + AuthRequest
├── scripts/           # Scripts de instalación y mantenimiento
│   ├── setup_all.sh     # Instalación idempotente
│   ├── backup_db.sh     # Backup SQLite comprimido
│   ├── ingestar_docs.py # RAG SQLite (desactivado sin proveedor de embeddings)
│   ├── convertir_pdf_a_md.sh  # PDF → Markdown
│   └── generate_ssl.sh  # Certificado autofirmado opcional (TLS)
├── ssl/               # Certificados TLS opcionales (ignorados por Git)
├── pdf/               # PDFs de entrada (ignorados por Git)
├── markdown/          # Markdown generados (ignorados por Git)
├── biblioteca/        # Corpus para RAG (documentos core versionados)
│   ├── 00-ordenamiento-completo.md
│   ├── 01-constituciones.md
│   ├── 02-tratados-internacionales.md
│   ├── 03-tratados-interprovinciales.md
│   ├── 04-codigos-de-fondo.md
│   ├── 05-codigos-procesales.md
│   ├── 06-leyes-especiales-nacionales.md
│   ├── 07-leyes-especiales-rio-negro.md
│   ├── README.md
│   ├── indice.json
│   ├── bibliografia_obligatoria.txt
│   ├── bibliografia_obligatoria_perito.txt
│   └── integracion-openwebui.md
├── basededatos/         # base de datos SQLite (ignorada por Git)
├── backups/           # Backups comprimidos (ignorados por Git)
├── expedientes/       # Expedientes de trabajo (ignorados por Git)
├── agentes/           # Perfiles de agentes propios
│   ├── agente_administrador.md
│   ├── agente_investigacion.md
│   ├── agente_documentacion.md
│   ├── agente_expedientes.md
│   ├── agente_soporte.md
│   └── agente_perito_forense.md
├── agency-agents/       # Submódulo: biblioteca de especialistas externos
├── markitdown/          # Submódulo: conversor PDF → Markdown
├── docs/              # Documentación extendida
│   ├── arquitectura.md
│   ├── instalacion.md
│   ├── operacion.md
│   ├── seguridad.md
│   ├── agentes.md
│   ├── README.md
│   └── assets/          # Diagramas SVG
├── biblioteca-normativa/  # Normativas completas (gitignorado, solo disco)
├── peritaje-informatico-forense/  # Recursos forenses (gitignorado, solo disco)
└── scripts/
    └── ...
```

## 🤖 Arquitectura de Agentes

### Jerarquía

1. **Administrador Principal** — coordina, delega y valida todo el flujo
2. **Investigación** — consulta la biblioteca y la base vectorial SQLite
3. **Documentación** — mantiene `docs/` y `AGENTS.md`
4. **Análisis de Expedientes** — procesa `expedientes/`
5. **Soporte Técnico** — salud de servicios, logs y recuperación
6. **Perito Informático Forense** — análisis técnico, trazabilidad y pericia de evidencia digital

### Modelos Recomendados

| Agente | Modelo | Propósito |
|---|---|---|
| Administrador Principal | `moonshotai/kimi-k3.2-flash` (OpenRouter) / FreeLLMAPI | Razonamiento complejo |
| Investigación | OpenRouter / FreeLLMAPI + RAG SQLite existente | Búsqueda semántica en SQLite (768 dim) |
| Documentación | OpenRouter / FreeLLMAPI | Redacción y formateo |
| Análisis de Expedientes | OpenRouter (texto/visión) / FreeLLMAPI | Procesamiento de texto e imágenes |
| Soporte Técnico | OpenRouter / FreeLLMAPI | Monitoreo y recuperación |
| Perito Informático Forense | `moonshotai/kimi-k3.2-flash` (OpenRouter, tools) / FreeLLMAPI | Evidencia digital y dictamen pericial |

> **Nota sobre tools:** sin modelos locales, todo el *tool calling* se resuelve con OpenRouter o FreeLLMAPI. Para el RAG SQLite existente no hay reingesta local mientras no se configure un proveedor de embeddings.

### Comandos de Control

| Acción | Comando |
|---|---|
| Ver estado de archivos | `git status --short` |
| Ver estado de servicios | `docker compose ps` |
| Ingesta de conocimiento (RAG) | `python3 scripts/ingestar_docs.py` (desactivada sin proveedor de embeddings) |
| Backup manual | `./scripts/backup_db.sh` |
| Conversión PDF → MD | `./scripts/convertir_pdf_a_md.sh` |
| Instalación completa | `./scripts/setup_all.sh` |

## 🐋 Servicios Docker

### Composición (`docker-compose.yml`)

El archivo `docker-compose.yml` levanta 4 servicios en una red bridge `celv1_net`:

1. **freellmapi** — agregador de modelos gratuitos OpenAI-compatible (API en `127.0.0.1:3001`)
2. **openwebui** — interfaz web de IA (protegida por Authelia, `127.0.0.1:9300`)
3. **authelia** — capa de autenticación 2FA TOTP (portal en `127.0.0.1:9091`)
4. **nginx-proxy** — proxy inverso HTTP local (puertos `127.0.0.1:9080` y `9091`)

### Red y Volúmenes

- **Red**: `celv1_net` (bridge Docker)
- **Volúmenes**: `openwebui_data` (persistencia de OpenWebUI en `/app/backend/data`), `./freellmapi/data` (base y configuración local de FreeLLMAPI, ignorada por Git)
- **Bind mounts**: `./nginx/default.conf`, `./authelia/config` (solo HTTP, sin TLS)

## 🔐 Seguridad

### Credenciales de Desarrollo

- **Usuario Authelia**: `soporte` / `soporte` **(CAMBIAR antes de producción)**
- **OpenRouter API Key**: configurar en `.env` (se usa `moonshotai/kimi-k3.2-flash`)
- **FreeLLMAPI API Key**: `FREELMAPI_API_KEY` en `.env` (clave unificada del panel local)
- **Contraseña SQLite**: sin protección adicional (archivo en `basededatos/`)

### Checklist antes de Producción

- [ ] Rotar `OPENROUTER_API_KEY` si estuvo expuesta
- [ ] Cambiar contraseña de `soporte` en `authelia/config/users.yml`
- [ ] Eliminar/regenerar `authelia/config/totp-soporte.*`
- [ ] Reemplazar los tres secretos de `authelia/config/configuration.yml`
- [ ] **No exponer este modo fuera de localhost sin TLS**
- [ ] Restringir puertos publicados (`127.0.0.1:` o firewall)
- [ ] Verificar login único y `ENABLE_LOGIN_FORM=false`
- [ ] Revisar `docker compose config` y logs de arranque
- [ ] Verificar que `.env`, `ssl/`, `backups/`, `expedientes/` y `*.db` no estén en Git
- [ ] Configurar backups externos/offsite si los datos son críticos

## 📦 Instalación Rápida

```bash
# 1. Clonar e inicializar
git clone <URL> CELV1
cd CELV1
git submodule update --init --recursive

# 2. Configurar entorno
cp .env.example .env
chmod 600 .env
# EDITAR: OPENROUTER_API_KEY, FREELMAPI_API_KEY, DEFAULT_OPENROUTER_MODEL, TIMEZONE

# 3. Levantar servicios
./scripts/setup_all.sh

# 4. Acceder
#   - Abrir http://127.0.0.1:9080
#   - Login: soporte / soporte (dev) + TOTP (QR en authelia/config/totp-soporte.png)
#   - Al entrar, OpenWebUI recibe headers Remote-* y hace auto-login
```

## 📜 Licencia

![MIT License](https://img.shields.io/badge/License-MIT-yellow.svg)

Copyright (c) 2026 CEL V1 AI Env

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## 🔄 Actualización y Mantenimiento

### Proveedores de modelos

- **OpenRouter**: catálogo remoto; modelo por defecto `moonshotai/kimi-k3.2-flash`.
- **FreeLLMAPI**: agregador gratuito en `http://freellmapi:3001/v1` (host `127.0.0.1:3001`),
  modelo `auto` para enrutado automático. Configuración y base en `./freellmapi/` (ignorado por Git).

### Actualizar documentación RAG

```bash
# Desactivado: requiere proveedor de embeddings (Ollama fue eliminado)
python3 scripts/ingestar_docs.py
```

### Backup y Restore

```bash
# Backup
./scripts/backup_db.sh

# Restore
tar -xzf backups/backup_db_YYYYMMDD_HHMMSS.tar.gz -C /tmp/restore
cp /tmp/restore/documentos.db basededatos/documentos.db
```

### Logs

```bash
docker compose logs -f --tail=100 openwebui
docker compose logs -f --tail=100 authelia
docker compose logs -f --tail=100 nginx-proxy
docker compose logs -f --tail=100 freellmapi
```
