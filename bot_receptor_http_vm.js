// Carga variables de entorno desde .env para ejecutar el helper en la VM.
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const express = require('express');
const { Client, GatewayIntentBits } = require('discord.js');

// App HTTP usada por la app iOS para consultar eventos y enviar mensajes.
const app = express();
const port = Number(process.env.PORT || 3100);
app.use(express.json());

// Cliente de Discord usado por el helper para enviar mensajes y observar el canal.
const client = new Client({
  intents: [
    GatewayIntentBits.Guilds,
    GatewayIntentBits.GuildMessages,
    GatewayIntentBits.MessageContent,
  ],
});

// Variables de entorno necesarias para conectar el bot y enrutar alertas.
const TOKEN_BOT_RECEPTOR = process.env.TOKEN_BOT_RECEPTOR;
const ID_CANAL_DESTINO = process.env.ID_CANAL_DESTINO;
const ID_DEL_ROL = process.env.ID_DEL_ROL;
const ID_PVP_NORMAL_ROL = process.env.ID_PVP_NORMAL_ROL;
const ID_PVP_EVENT_ROL = process.env.ID_PVP_EVENT_ROL;
const ALERT_API_TOKEN = process.env.ALERT_API_TOKEN;
const MONITORED_CHANNEL_ID = process.env.MONITORED_CHANNEL_ID || ID_CANAL_DESTINO;
const OLD_BOT_USER_ID = process.env.OLD_BOT_USER_ID || '';
const IMPORT_BOT_MESSAGES = String(process.env.IMPORT_BOT_MESSAGES || 'true').toLowerCase() !== 'false';

// Sin token ni canal no se puede levantar el helper.
if (!TOKEN_BOT_RECEPTOR || !ID_CANAL_DESTINO) {
  console.error('❌ Missing required environment variables: TOKEN_BOT_RECEPTOR and ID_CANAL_DESTINO are required.');
  process.exit(1);
}

// Archivos locales donde se persisten eventos y registros de dispositivos.
const EVENTS_FILE = path.join(__dirname, 'events.json');
const DEVICES_FILE = path.join(__dirname, 'devices.json');
const MAX_EVENTS = 100;
const MAX_DEVICES = 200;

// Carga un archivo JSON que debería contener un arreglo.
function loadJsonArray(file) {
  try {
    const raw = fs.readFileSync(file, 'utf8');
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

// Estado en memoria inicializado desde disco.
let events = loadJsonArray(EVENTS_FILE);
let registeredDevices = loadJsonArray(DEVICES_FILE);
const seenDiscordMessageIds = new Set(
  events.map((event) => event.discordMessageId).filter(Boolean)
);

function saveEvents() {
  fs.writeFileSync(EVENTS_FILE, JSON.stringify(events, null, 2));
}

function saveDevices() {
  fs.writeFileSync(DEVICES_FILE, JSON.stringify(registeredDevices, null, 2));
}

// Agrega o actualiza un evento en el historial local.
function addEvent(type, title, body, extra = {}) {
  const event = {
    id: extra.id || `evt_${Date.now()}`,
    type,
    title,
    body,
    source: extra.source || 'http-api',
    createdAt: extra.createdAt || new Date().toISOString(),
    discordMessageId: extra.discordMessageId || null,
  };

  if (event.discordMessageId) {
    seenDiscordMessageIds.add(event.discordMessageId);
  }

  events = [event, ...events.filter((existing) => existing.id !== event.id)].slice(0, MAX_EVENTS);
  saveEvents();
  return event;
}

// Guarda un dispositivo registrado para futuras pruebas o evolución a push real.
function registerDevice({ token, platform, appBundleId, environment }) {
  const now = new Date().toISOString();
  const device = {
    token,
    platform: platform || 'unknown',
    appBundleId: appBundleId || 'unknown',
    environment: environment || 'unknown',
    registeredAt: now,
    updatedAt: now,
  };

  registeredDevices = [
    { ...device, ...(registeredDevices.find((existing) => existing.token === token) || {}), updatedAt: now },
    ...registeredDevices.filter((existing) => existing.token !== token),
  ].slice(0, MAX_DEVICES);

  saveDevices();
  return registeredDevices[0];
}

// Middleware de autenticación simple por bearer token.
function requireAuth(req, res, next) {
  if (!ALERT_API_TOKEN) return next();
  const header = req.get('authorization') || '';
  const token = header.startsWith('Bearer ') ? header.slice('Bearer '.length) : null;
  if (token !== ALERT_API_TOKEN) return res.status(401).json({ error: 'Unauthorized' });
  next();
}

// Envía un mensaje al canal objetivo, opcionalmente mencionando un rol.
async function sendAlert(roleId, content) {
  const canal = await client.channels.fetch(ID_CANAL_DESTINO);
  if (!canal) throw new Error('Canal destino no encontrado');
  const prefix = roleId ? `<@&${roleId}> ` : '';
  await canal.send(`${prefix}${content}`.trim());
}

// Flujo común para enviar una alerta a Discord y persistir el evento localmente.
async function handleAlert({ type, title, body, roleId, decorate }) {
  const content = decorate ? decorate(body) : body;
  await sendAlert(roleId, content);
  return addEvent(type, title, body, { source: 'http-api' });
}

// Limpia menciones y espacios extra para facilitar clasificación de mensajes.
function normalizeContent(text) {
  return String(text || '')
    .replace(/<@&\d+>/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

// Intenta mapear un mensaje de Discord a un tipo de evento conocido.
function classifyDiscordMessage(text) {
  const normalized = normalizeContent(text);
  const lower = normalized.toLowerCase();

  if (lower.includes('double coins')) {
    return {
      type: 'doublecoins',
      title: 'Double Coins',
      body: normalized,
    };
  }

  if (lower.includes('antimatter pvp arena') || lower.includes('pvp arena has opened')) {
    return {
      type: 'pvp_normal',
      title: 'PvP Normal',
      body: normalized,
    };
  }

  if (lower.includes('plasma events are being hosted') || lower.includes('join to win some shiny plasma coins')) {
    return {
      type: 'plasma_event',
      title: 'Plasma Event',
      body: normalized,
    };
  }

  return null;
}

// Decide si un mensaje entrante del canal observado debe importarse como evento.
function shouldImportDiscordMessage(message) {
  if (!IMPORT_BOT_MESSAGES) return false;
  if (!message?.author) return false;
  if (message.channelId !== MONITORED_CHANNEL_ID) return false;
  if (OLD_BOT_USER_ID && message.author.id !== OLD_BOT_USER_ID) return false;
  if (!OLD_BOT_USER_ID && !message.author.bot) return false;
  if (seenDiscordMessageIds.has(message.id)) return false;
  return true;
}

// Al conectar, deja trazas útiles para diagnóstico.
client.on('ready', () => {
  console.log(`✅ Bot receptor HTTP conectado como ${client.user.tag}`);
  console.log(`👀 Watching channel ${MONITORED_CHANNEL_ID} for Discord alerts`);
  if (OLD_BOT_USER_ID) {
    console.log(`🤖 Filtering to old bot user ID ${OLD_BOT_USER_ID}`);
  } else {
    console.log('🤖 OLD_BOT_USER_ID not set; importing matching messages from any bot in the monitored channel');
  }
});

// Observa mensajes del canal y los importa como eventos cuando corresponda.
client.on('messageCreate', (message) => {
  try {
    if (!shouldImportDiscordMessage(message)) return;

    const classified = classifyDiscordMessage(message.content);
    if (!classified) return;

    const event = addEvent(classified.type, classified.title, classified.body, {
      id: `discord_${message.id}`,
      source: `discord:${message.author.id}`,
      createdAt: message.createdAt.toISOString(),
      discordMessageId: message.id,
    });

    console.log(`📥 Imported Discord event ${event.type} from message ${message.id}`);
  } catch (error) {
    console.error('❌ Error importing Discord message:', error);
  }
});

// Ruta de salud para verificar que el helper está arriba.
app.get('/health', (_req, res) => {
  res.json({
    ok: true,
    source: 'http-api',
    monitoredChannelId: MONITORED_CHANNEL_ID,
    importBotMessages: IMPORT_BOT_MESSAGES,
    oldBotUserIdConfigured: Boolean(OLD_BOT_USER_ID),
    registeredDeviceCount: registeredDevices.length,
    pushArchitecture: 'registration-only',
  });
});

// Devuelve el evento más reciente o null si todavía no existe ninguno.
app.get('/events/latest', (_req, res) => {
  res.json(events[0] ?? null);
});

// Lista eventos con límite opcional y filtro "since".
app.get('/events', (req, res) => {
  const limit = Number(req.query.limit || 20);
  const since = req.query.since ? new Date(String(req.query.since)) : null;
  let result = [...events];
  if (since && !Number.isNaN(since.getTime())) {
    result = result.filter((event) => new Date(event.createdAt) > since);
  }
  res.json(result.slice(0, limit));
});

// Lista dispositivos registrados. Hoy es más diagnóstico que otra cosa.
app.get('/devices', requireAuth, (_req, res) => {
  res.json({
    count: registeredDevices.length,
    devices: registeredDevices,
  });
});

// Registra un dispositivo de la app para una posible evolución futura a push real.
app.post('/devices/register', requireAuth, (req, res) => {
  const token = String(req.body?.token || '').trim();
  if (!token) {
    return res.status(400).json({ error: 'Device token is required' });
  }

  const device = registerDevice({
    token,
    platform: String(req.body?.platform || 'ios'),
    appBundleId: String(req.body?.appBundleId || 'unknown'),
    environment: String(req.body?.environment || 'unknown'),
  });

  console.log(`📱 Registered device ${device.platform} ${device.environment} ${device.appBundleId}`);
  res.status(201).json({ ok: true, device, pushReady: false, note: 'APNs send not wired yet; registration stored.' });
});

// Envía un mensaje libre al canal de Discord.
app.post('/messages/send', requireAuth, async (req, res) => {
  try {
    const text = String(req.body?.text || '').trim();
    if (!text) {
      return res.status(400).json({ error: 'Message text is required' });
    }

    const canal = await client.channels.fetch(ID_CANAL_DESTINO);
    if (!canal) throw new Error('Canal destino no encontrado');
    await canal.send(text);

    res.status(201).json({ ok: true });
  } catch (error) {
    console.error('❌ Error sending plain message:', error);
    res.status(500).json({ error: 'Failed to send message' });
  }
});

// Endpoint específico para la alerta de Double Coins.
app.post('/alerts/doublecoins', requireAuth, async (req, res) => {
  try {
    const contenido = String(req.body?.content || '').trim();
    const body = `${contenido} Double Coins will be hosted in 2 hours in Plasma Survival`.trim();
    const event = await handleAlert({
      type: 'doublecoins',
      title: 'Double Coins',
      body,
      roleId: ID_DEL_ROL,
      decorate: (text) => `💀 ${text}`,
    });
    res.status(201).json({ ok: true, event });
  } catch (error) {
    console.error('❌ Error handling doublecoins alert:', error);
    res.status(500).json({ error: 'Failed to send alert' });
  }
});

// Endpoint específico para la arena PvP normal.
app.post('/alerts/pvp-normal', requireAuth, async (_req, res) => {
  try {
    const body = 'The AntiMatter PvP Arena has opened! Battle players for plasma coins and kills! ⚔️🔥';
    const event = await handleAlert({
      type: 'pvp_normal',
      title: 'PvP Normal',
      body,
      roleId: ID_PVP_NORMAL_ROL,
    });
    res.status(201).json({ ok: true, event });
  } catch (error) {
    console.error('❌ Error handling PvP Normal alert:', error);
    res.status(500).json({ error: 'Failed to send alert' });
  }
});

// Endpoint específico para eventos de Plasma.
app.post('/alerts/plasma-event', requireAuth, async (_req, res) => {
  try {
    const body = 'Plasma events are being hosted! Come and join to win some shiny plasma coins!';
    const event = await handleAlert({
      type: 'plasma_event',
      title: 'Plasma Event',
      body,
      roleId: ID_PVP_EVENT_ROL,
      decorate: (text) => `${text} ❗ ⭐`,
    });
    res.status(201).json({ ok: true, event });
  } catch (error) {
    console.error('❌ Error handling plasma event alert:', error);
    res.status(500).json({ error: 'Failed to send alert' });
  }
});

// Arranca el servidor HTTP local dentro de la VM.
app.listen(port, () => {
  console.log(`🌐 HTTP API listening on port ${port}`);
});

// Inicia sesión del bot en Discord.
client.login(TOKEN_BOT_RECEPTOR);
