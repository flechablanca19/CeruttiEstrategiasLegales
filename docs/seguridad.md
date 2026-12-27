# Seguridad

## Gestión de secretos

- `.env` está ignorado por Git y contiene `OPENROUTER_API_KEY`, `FREELMAPI_API_KEY` y
  configuración local.
- `./freellmapi/` (`.env` con `ENCRYPTION_KEY`, `freellmapi.config.json` y base
  `data/freeapi.db`) está ignorado por Git; sus claves están cifradas y la clave
  unificada nunca debe commitearse.
- Usar `.env.example` como plantilla; nunca copiar secretos reales a archivos versionados.
- Permisos recomendados: `chmod 600 .env`.
- La clave de OpenRouter se inyecta en el contenedor de OpenWebUI como
  `OPENAI_API_KEY` (formato compatible con OpenAI).
- Si una credencial se compartió, quedó en texto plano o se sospecha exposición:
  **revocarla y rotarla inmediatamente**.

## Authelia (2FA)

- Configuración en `authelia/config/configuration.yml` (esquema Authelia v4.38+, TOTP).
- Usuarios en `authelia/config/users.yml`.
- Credencial de desarrollo inicial: usuario `soporte` / contraseña `soporte`.
  **Debe cambiarse antes de cualquier exposición fuera de localhost.**
- TOTP de desarrollo pre-registrado para `soporte` en `authelia/config/db.sqlite3`;
  el QR local está en `authelia/config/totp-soporte.png` y el URI en
  `authelia/config/totp-soporte.txt` (ambos ignorados por Git). No commitearlos y
  regenerarlos/eliminarlos antes de producción.

Generar un hash nuevo de contraseña y actualizarlo en `users.yml`:

```bash
openssl passwd -6 'NuevaContraseñaSegura'
```

Cambiar también los secretos marcados con `CAMBIAR en producción` en `configuration.yml`:

```bash
openssl rand -hex 32   # identity_validation.reset_password.jwt_secret
openssl rand -hex 32   # session.secret
openssl rand -hex 32   # storage.encryption_key
```

## Modo HTTP local y TLS

- En desarrollo local el acceso es **solo HTTP en `127.0.0.1`**:
  `http://127.0.0.1:9080` (OpenWebUI) y `http://127.0.0.1:9091` (Authelia).
- Authelia exige URLs `https` en su configuración; Nginx adapta el flujo a HTTP
  local (reenvía `X-Forwarded-Proto: https`, reescribe la redirección por defecto
  a `http` y elimina el flag `Secure` de las cookies).
- **No exponer este modo fuera de localhost**: sin TLS las credenciales y sesiones
  viajan en claro. Para producción o red compartida, activar TLS real (por ejemplo
  con `scripts/generate_ssl.sh` como base o certificados de una CA confiable) y
  escuchar solo en la interfaz prevista.
- `scripts/generate_ssl.sh` y `ssl/` quedan como base opcional para TLS; los
  certificados (`ssl/*.pem`, `ssl/*.key`) están ignorados por Git.

## 2FA y flujo de autenticación

- Nginx valida cada request con `auth_request` contra Authelia
  (`/api/authz/auth-request`, implementación `AuthRequest`) antes de proxyar a OpenWebUI.
- El portal de login de Authelia se sirve por HTTP en `http://127.0.0.1:9091`
  (Nginx); el puerto interno `9091` de Authelia no está publicado en el host.
- La política de acceso para `127.0.0.1` exige `two_factor` para el grupo `admins`.
- Authelia aplica `regulation` contra fuerza bruta (5 intentos / 2 min, ban 5 min).
- OpenWebUI delega el login en Authelia: `ENABLE_LOGIN_FORM=false`,
  `ENABLE_SIGNUP=false`, y confía en los headers `Remote-Email`, `Remote-Name` y
  `Remote-Groups` inyectados por Nginx. El puerto directo `9300` está ligado a
  `127.0.0.1` y no expone el servicio a la red.
- Logs: `json-file` con rotación (10 MB × 3) y `GLOBAL_LOG_LEVEL=INFO`; evitar
  subir logs a nivel `DEBUG` en producción porque pueden incluir datos de sesión.

## Base de datos y backups

- `basededatos/*.db`, `backups/`, `expedientes/` están ignorados por Git.
- Los backups se empaquetan en `backups/` con retención de 14 días.
- Proteger los directorios con permisos de usuario adecuados.

## Checklist antes de producción

- [ ] Rotar `OPENROUTER_API_KEY` y `FREELMAPI_API_KEY` si estuvieron expuestas.
- [ ] Cambiar contraseña de `soporte` en `authelia/config/users.yml`.
- [ ] Eliminar/regenerar `authelia/config/totp-soporte.*` y el TOTP de desarrollo
      en `authelia/config/db.sqlite3`.
- [ ] Reemplazar los tres secretos de `authelia/config/configuration.yml`.
- [ ] Activar TLS real si el servicio se expone fuera de localhost y reemplazar
      certificados autofirmados por certificados de CA confiable.
- [ ] Restringir puertos publicados (usar `127.0.0.1:` o firewall) y confirmar que
      OpenWebUI (`9080`), portal Authelia (`9091`), FreeLLMAPI (`127.0.0.1:3001`) y
      el acceso directo de OpenWebUI (`127.0.0.1:9300`) solo escuchan en localhost.
- [ ] Verificar que el login único funcione (Authelia → headers → OpenWebUI) y que
      `ENABLE_LOGIN_FORM=false` impida saltarse la 2FA.
- [ ] Revisar `docker compose config` y logs de arranque.
- [ ] Verificar que `.env`, `ssl/`, `backups/`, `expedientes/` y `*.db` no estén en Git.
- [ ] Configurar backups externos/offsite si los datos son críticos.
