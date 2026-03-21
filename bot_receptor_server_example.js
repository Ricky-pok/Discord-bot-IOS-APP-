require('dotenv').config();
const express = require('express');
const { Client, GatewayIntentBits } = require('discord.js');

const app = express();
const port = process.env.PORT || 3000;

app.use(express.json());

const client = new Client({
  intents: [GatewayIntentBits.Guilds],
});

const TOKEN_BOT_RECEPTOR = process.env.TOKEN_BOT_RECEPTOR;
const ID_CANAL_DESTINO = process.env.ID_CANAL_DESTINO;
const ID_DEL_ROL = process.env.ID_DEL_ROL;
const ID_PVP_NORMAL_ROL = process.env.ID_PVP_NORMAL_ROL;
const ID_PVP_EVENT_ROL = process.env.ID_PVP_EVENT_ROL;
const ALERT_API_TOKEN = process.env.ALERT_API_TOKEN;
const MOCK_DISCORD_SEND = String(process.env.MOCK_DISCORD_SEND || '').toLowerCase() === 'true';

const events = [];
const MAX_EVENTS = 100;

function addEvent(type, title, body) {
  const event = {
    id: `evt_${Date.now()}`,
    type,
    title,
    body,
    source: 'http-api',
    createdAt: new Date().toISOString(),
  };

  events.unshift(event);
  if (events.length > MAX_EVENTS) events.pop();
  return event;
}

function requireAuth(req, res, next) {
  if (!ALERT_API_TOKEN) return next();

  const header = req.get('authorization') || '';
  const token = header.startsWith('Bearer ') ? header.slice('Bearer '.length) : null;

  if (token !== ALERT_API_TOKEN) {
    return res.status(401).json({ error: 'Unauthorized' });
  }

  next();
}

async function sendAlert(roleId, content) {
  if (MOCK_DISCORD_SEND) {
    console.log(`[mock-discord] would send to channel ${ID_CANAL_DESTINO} for role ${roleId}: ${content}`);
    return;
  }

  if (!TOKEN_BOT_RECEPTOR) throw new Error('TOKEN_BOT_RECEPTOR is required when MOCK_DISCORD_SEND=false');
  if (!ID_CANAL_DESTINO) throw new Error('ID_CANAL_DESTINO is required when MOCK_DISCORD_SEND=false');

  const canal = await client.channels.fetch(ID_CANAL_DESTINO);
  if (!canal) throw new Error('Canal destino no encontrado');
  await canal.send(`<@&${roleId}> ${content}`);
}

async function handleAlert({ type, title, body, roleId, decorate }) {
  const content = decorate ? decorate(body) : body;
  await sendAlert(roleId, content);
  return addEvent(type, title, body);
}

client.on('ready', () => {
  console.log(`✅ Bot receptor conectado como ${client.user.tag}`);
});

app.get('/health', (_req, res) => {
  res.json({ ok: true });
});

app.get('/events/latest', (_req, res) => {
  res.json(events[0] ?? null);
});

app.get('/events', (req, res) => {
  const limit = Number(req.query.limit || 20);
  const since = req.query.since ? new Date(String(req.query.since)) : null;

  let result = [...events];
  if (since && !Number.isNaN(since.getTime())) {
    result = result.filter((event) => new Date(event.createdAt) > since);
  }

  res.json(result.slice(0, limit));
});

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

app.listen(port, () => {
  console.log(`🌐 API listening on port ${port}`);
  if (MOCK_DISCORD_SEND) {
    console.log('🧪 MOCK_DISCORD_SEND=true — Discord sends are being simulated locally');
  }
});

if (!MOCK_DISCORD_SEND) {
  client.login(TOKEN_BOT_RECEPTOR);
}
