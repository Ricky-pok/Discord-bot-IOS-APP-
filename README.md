# bot_discord_notification

Proyecto privado para recibir alertas de Plasma Corp en iPhone y reenviar / sincronizar eventos desde un bot de Discord mediante un helper HTTP en una VM.

## Qué incluye

- app iOS en **SwiftUI**
- helper HTTP en **Node.js + Express + discord.js**
- importación de mensajes del canal de Discord hacia un feed de eventos
- envío manual de mensajes al canal
- notificaciones **locales** en iPhone mientras la app está abierta

## Estructura

- `bot_discord_notification/` → código fuente de la app iOS
- `bot_receptor_http_vm.js` → helper HTTP real para la VM
- `bot_receptor_server_example.js` → ejemplo simple / modo local de prueba
- `restart_http_bot.sh` → script de reinicio del helper
- `bot-receptor-http.service` → ejemplo de servicio `systemd`
- `.env.example` → variables de entorno de ejemplo

## Endpoints principales

- `GET /health`
- `GET /events`
- `GET /events/latest`
- `POST /messages/send`
- `POST /alerts/doublecoins`
- `POST /alerts/pvp-normal`
- `POST /alerts/plasma-event`

## Auth

Si defines `ALERT_API_TOKEN`, envía:

`Authorization: Bearer <ALERT_API_TOKEN>`

## Variables de entorno

Revisa `.env.example`.

Las más importantes son:

- `TOKEN_BOT_RECEPTOR`
- `ID_CANAL_DESTINO`
- `ALERT_API_TOKEN`
- `PORT`

## Configuración de la app iOS

Antes de compilar, cambia los valores de ejemplo del cliente iOS por tu servidor real:

- URL base del helper HTTP
- token bearer de la API
- configuración de App Transport Security si usas HTTP en vez de HTTPS

Este repo se dejó con valores seguros de ejemplo para subirlo a GitHub, no con secretos reales.

## Desarrollo local del helper

```bash
cp .env.example .env
npm install
npm start
```

## Notas

- No subas `.env`, logs ni archivos generados.
- Si vas a usar la VM en producción, lo mejor es correr el helper como servicio `systemd`.
- La app actual usa notificaciones locales; push remotas reales requerirían APNs.
