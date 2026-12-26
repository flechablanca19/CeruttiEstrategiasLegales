# Operación y mantenimiento

## Ingesta de documentos (RAG)

1. Copiar archivos a `biblioteca/` (corpus general) o `expedientes/` (casos).
   Formatos soportados: `.txt`, `.md`, `.csv`, `.pdf` (requiere `pymupdf`),
   `.png`, `.jpg`, `.jpeg`, `.webp` (descripción vía `llava`).
2. Asegurarse de que Ollama esté activo y con el modelo de embeddings descargado.
3. Ejecutar:

```bash
python3 scripts/ingestar_docs.py
```

- La base está en `basededatos/documentos.db`.
- Se evitan duplicados por `(relative_path, file_hash)`.
- Cada documento guarda texto, embedding float32 (768 dimensiones con
  `nomic-embed-text`) y metadatos.
- El script recorre subcarpetas e ignora archivos ocultos.
- Si Ollama no está disponible, informa el error y continúa con el resto.

## Backups

```bash
./scripts/backup_db.sh
```

- Genera `backups/backup_db_YYYYMMDD_HHMMSS.tar.gz` con `documentos.db` y `metadata.txt`.
- Verifica integridad con `PRAGMA integrity_check`.
- Retención: 14 días.
- Cron instalado por `setup_all.sh`:

```cron
0 3 * * * /ruta/a/CELV1/scripts/backup_db.sh
```

- Log: `scripts/backup.log`.

Restaurar un backup:

```bash
tar -xzf backups/backup_db_YYYYMMDD_HHMMSS.tar.gz -C /tmp/restore
cp /tmp/restore/documentos.db basededatos/documentos.db
```

## Certificados SSL

```bash
./scripts/generate_ssl.sh
```

- Genera `ssl/fullchain.pem` y `ssl/privkey.pem` autofirmados para `localhost`.
- Reejecutar `docker compose restart nginx-proxy` tras cambiarlos.
- En producción, reemplazar por certificados de una CA confiable.

## Login y sesiones (Authelia + OpenWebUI)

- Acceso normal: **https://127.0.0.1:9443**.
- Portal de Authelia: **http://127.0.0.1:9091**.
- El login es único: Authelia valida usuario + TOTP y Nginx pasa los headers
  `Remote-User`, `Remote-Email`, `Remote-Name`, `Remote-Groups` a OpenWebUI.
- OpenWebUI tiene `ENABLE_LOGIN_FORM=false`; el puerto directo `127.0.0.1:9300`
  queda solo para depuración local.
- Si se cambia el dominio o se accede desde otra máquina, actualizar:
  `authelia/config/configuration.yml` (`cookies`, `authelia_url`, `rules`),
  `nginx/default.conf` (`server_name`, redirección a `127.0.0.1:9091`) y
  los certificados.

## Logs y diagnóstico

```bash
docker compose ps
docker compose logs -f --tail=100 openwebui
docker compose logs -f --tail=100 authelia
docker compose logs -f --tail=100 nginx-proxy
docker compose logs -f --tail=100 ollama
tail -f scripts/setup_all.log
tail -f scripts/backup.log
```

- Todos los contenedores usan rotación `json-file` (`10m` × 3 archivos).
- OpenWebUI emite logs en nivel `INFO` (`GLOBAL_LOG_LEVEL`, `LOG_LEVEL`).
- Para más detalle temporalmente: cambiar `GLOBAL_LOG_LEVEL=DEBUG` en
  `docker-compose.yml` y reiniciar `openwebui`.

Puntos de control:

- `curl -k https://127.0.0.1:9443/health`
- `curl http://localhost:9080/health`
- `curl http://127.0.0.1:9091/api/health` (si está habilitado)
- `curl http://localhost:9143/api/tags`

## Solución de problemas de login

| Síntoma | Causa probable | Acción |
|---|---|---|
| Bucle de redirección a 9091 | Cookie/dominio de Authelia no coincide | Verificar `session.cookies` y `authelia_url` en `configuration.yml` |
| OpenWebUI pide login o muestra error | Header `Remote-Email` no llega | Revisar `docker compose logs nginx-proxy` y bloque `location /auth` |
| 401 tras login | Usuario sin grupo `admins` o política incorrecta | Revisar `users.yml` y `access_control` |
| TOTP rechazado | Reloj desincronizado | Verificar hora del host/contenedor (`TZ`) y código de 6 dígitos |
| Certificado inválido | Cert autofirmado no confiado | Aceptar excepción en dev o instalar CA/renovar `ssl/` |

## Mantenimiento habitual

| Tarea | Frecuencia | Comando |
|---|---|---|
| Backups | Diario (cron) | `scripts/backup_db.sh` |
| Ingesta de nuevos documentos | Según necesidad | `python3 scripts/ingestar_docs.py` |
| Revisar logs | Semanal | `docker compose logs --tail=200` |
| Actualizar submódulo | Mensual/revisado | `git submodule update --remote` |
| Renovar certificado dev | Anual | `rm ssl/*.pem && ./scripts/generate_ssl.sh` |
| Probar restore | Trimestral | Ver sección Restaurar un backup |
