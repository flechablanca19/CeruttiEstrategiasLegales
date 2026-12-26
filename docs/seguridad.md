# Seguridad

## Gestión de secretos

- `.env` está ignorado por Git y contiene `OPENROUTER_API_KEY` y configuración local.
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

## TLS / Nginx

- `scripts/generate_ssl.sh` crea un certificado autofirmado solo para desarrollo local.
- Los certificados (`ssl/*.pem`, `ssl/*.key`) están ignorados por Git.
- En producción, usar certificados de una CA real y mantener `ssl/` con permisos
  restrictivos (`600` para la clave privada).
- Nginx aplica HSTS y cabeceras de no-caché sobre el proxy a OpenWebUI.

## 2FA y flujo de autenticación

- Nginx valida cada request con `auth_request` contra Authelia
  (`/api/authz/forward-auth`) antes de proxyar a OpenWebUI.
- La política de acceso para `localhost` exige `two_factor` para el grupo `admins`.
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

- [ ] Rotar `OPENROUTER_API_KEY` si estuvo expuesta.
- [ ] Cambiar contraseña de `soporte` en `authelia/config/users.yml`.
- [ ] Reemplazar los tres secretos de `authelia/config/configuration.yml`.
- [ ] Reemplazar certificados autofirmados por certificados de CA confiable.
- [ ] Restringir puertos publicados (usar `127.0.0.1:` o firewall) y confirmar que
      OpenWebUI/Authelia directos solo escuchan en localhost.
- [ ] Verificar que el login único funcione (Authelia → headers → OpenWebUI) y que
      `ENABLE_LOGIN_FORM=false` impida saltarse la 2FA.
- [ ] Revisar `docker compose config` y logs de arranque.
- [ ] Verificar que `.env`, `ssl/`, `backups/`, `expedientes/` y `*.db` no estén en Git.
- [ ] Configurar backups externos/offsite si los datos son críticos.
