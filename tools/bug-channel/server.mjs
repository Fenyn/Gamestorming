#!/usr/bin/env node
// Bug channel: a Claude Code channel server for in-game bug reports.
//
// Claude Code starts this over stdio (see .mcp.json). It also listens on
// 127.0.0.1:<BUG_CHANNEL_PORT, default 8790> for the Godot addon
// godot-base/addons/bug_reporter:
//   POST /report    {"reports": ["<abs report dir>", ...], "batch": bool}
//                   pushes one channel event into the session
//   GET  /replies?after=<id>   replies Claude sent with the reply tool
//   GET  /health
//
// Zero dependencies. It speaks MCP JSON-RPC over stdio by hand and stays on
// protocol revisions before 2026-07-28, because Claude Code does not register a
// channel that negotiates that revision.
//
// Channels are a research preview. Start the session with
//   claude --dangerously-load-development-channels server:bug-channel
// (tools/bug-channel/claude-bugs.cmd does this). Without the flag the server
// still runs and the tools work, but events are dropped, so reports wait in
// the inbox for /bug-inbox.

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline';

const PORT = Number(process.env.BUG_CHANNEL_PORT || 8790);
const SUPPORTED_PROTOCOLS = ['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05'];
const FALLBACK_PROTOCOL = '2025-03-26';

const INSTRUCTIONS = [
  'In-game bug reports arrive as <channel source="bug-channel" report_ids="..." project="..." count="...">.',
  'They come from the running game (F1 in a debug build). Each report is a folder with shot.png (the frame),',
  'marked.png (his marks on it, if any), report.json (note, scene, camera, game state), log.txt and save files.',
  'Follow .claude/skills/bug-inbox/SKILL.md: read the images with the Read tool, find the code, fix it.',
  'When done with a report, call the reply tool with its report_id and one or two short sentences',
  '(what you changed, which file). The game shows the reply on screen. Use done=false for a question.',
].join(' ');

const TOOLS = [
  {
    name: 'reply',
    description:
      'Send a short reply to the running game about one bug report, and record its status in the report folder. ' +
      'done=true (default) marks the report handled. done=false keeps it open, for a question.',
    inputSchema: {
      type: 'object',
      properties: {
        report_id: { type: 'string', description: 'The report id (its folder name).' },
        text: { type: 'string', description: 'One or two sentences shown in the game.' },
        done: { type: 'boolean', description: 'Mark the report handled. Default true.' },
      },
      required: ['report_id', 'text'],
    },
  },
  {
    name: 'list_pending',
    description: 'List report folders sent to this server that have no reply marked done yet.',
    inputSchema: { type: 'object', properties: {} },
  },
];

// report_id -> absolute folder, for reports this server has seen
const known = new Map();
const replies = [];
let nextReplyId = 1;

// --- stdio JSON-RPC ---------------------------------------------------------

function write(msg) {
  process.stdout.write(JSON.stringify(msg) + '\n');
}

function log(...args) {
  process.stderr.write('[bug-channel] ' + args.join(' ') + '\n');
}

function notifyChannel(content, meta) {
  write({ jsonrpc: '2.0', method: 'notifications/claude/channel', params: { content, meta } });
}

function result(id, value) {
  write({ jsonrpc: '2.0', id, result: value });
}

function error(id, code, message) {
  write({ jsonrpc: '2.0', id, error: { code, message } });
}

function handle(msg) {
  const { id, method, params } = msg;
  if (id === undefined) return; // notifications from the client need no answer
  switch (method) {
    case 'initialize': {
      const asked = params?.protocolVersion;
      const protocolVersion = SUPPORTED_PROTOCOLS.includes(asked) ? asked : FALLBACK_PROTOCOL;
      return result(id, {
        protocolVersion,
        capabilities: { experimental: { 'claude/channel': {} }, tools: {} },
        serverInfo: { name: 'bug-channel', version: '1.0.0' },
        instructions: INSTRUCTIONS,
      });
    }
    case 'ping':
      return result(id, {});
    case 'tools/list':
      return result(id, { tools: TOOLS });
    case 'tools/call':
      return callTool(id, params?.name, params?.arguments || {});
    default:
      return error(id, -32601, `method not found: ${method}`);
  }
}

function callTool(id, name, args) {
  try {
    if (name === 'reply') {
      const text = String(args.text || '').trim();
      const reportId = String(args.report_id || '');
      if (!text || !reportId) throw new Error('report_id and text are required');
      const done = args.done !== false;
      const dir = known.get(reportId);
      if (dir) {
        fs.appendFileSync(path.join(dir, 'reply.md'), text + '\n');
        writeStatus(dir, done ? 'done' : 'question');
      }
      replies.push({ id: nextReplyId++, report_id: reportId, text, done });
      if (replies.length > 200) replies.splice(0, replies.length - 200);
      const where = dir ? '' : ' (report folder unknown to this server, so no status file was written)';
      return result(id, { content: [{ type: 'text', text: 'sent' + where }] });
    }
    if (name === 'list_pending') {
      const pending = [...known.entries()]
        .filter(([, dir]) => readStatus(dir) !== 'done')
        .map(([rid, dir]) => `${rid}\t${dir}`);
      return result(id, { content: [{ type: 'text', text: pending.join('\n') || 'none' }] });
    }
    return error(id, -32602, `unknown tool: ${name}`);
  } catch (e) {
    return result(id, { isError: true, content: [{ type: 'text', text: String(e.message || e) }] });
  }
}

function writeStatus(dir, state) {
  const file = path.join(dir, 'status.json');
  fs.writeFileSync(file, JSON.stringify({ state, at: new Date().toISOString() }, null, 2));
}

function readStatus(dir) {
  try {
    return JSON.parse(fs.readFileSync(path.join(dir, 'status.json'), 'utf8')).state;
  } catch {
    return 'new';
  }
}

const rl = readline.createInterface({ input: process.stdin });
rl.on('line', (line) => {
  if (!line.trim()) return;
  let msg;
  try {
    msg = JSON.parse(line);
  } catch {
    return;
  }
  for (const m of Array.isArray(msg) ? msg : [msg]) {
    try {
      handle(m);
    } catch (e) {
      log('handler error', e.stack || e);
    }
  }
});
rl.on('close', () => process.exit(0));

// --- reports -----------------------------------------------------------------

function loadReport(dir) {
  const abs = path.resolve(dir);
  const json = JSON.parse(fs.readFileSync(path.join(abs, 'report.json'), 'utf8'));
  if (path.basename(abs) !== json.id) throw new Error(`folder name does not match report id: ${abs}`);
  return { abs, json };
}

function describe({ abs, json }) {
  const files = (json.files || []).map((f) => path.join(abs, f));
  const lines = [
    `Report ${json.id}`,
    `Note: ${json.note || '(no note)'}`,
    `Project dir: ${json.project_dir}`,
    `Scene: ${json.scene || '(none)'}`,
  ];
  if (files.some((f) => f.endsWith('marked.png'))) {
    lines.push('Red marks on marked.png show the problem. shot.png is the clean frame.');
  }
  lines.push('Files:', ...files.map((f) => `  ${f}`), `  ${path.join(abs, 'report.json')}`);
  return lines.join('\n');
}

function acceptReports(dirs, batch) {
  const loaded = [];
  const failed = [];
  for (const d of dirs) {
    try {
      const r = loadReport(String(d));
      known.set(r.json.id, r.abs);
      writeStatus(r.abs, 'sent');
      loaded.push(r);
    } catch (e) {
      failed.push(`${d}: ${e.message}`);
    }
  }
  if (loaded.length === 0) return { ok: false, failed };
  const header = batch
    ? `${loaded.length} bug reports from a playtest batch. Work through them in order.`
    : 'Bug report from the running game.';
  notifyChannel([header, '', ...loaded.map(describe).join('\n\n').split('\n')].join('\n'), {
    report_ids: loaded.map((r) => r.json.id).join(','),
    project: String(loaded[0].json.project_name || ''),
    count: String(loaded.length),
  });
  return { ok: true, failed };
}

// --- HTTP for the game -------------------------------------------------------

function send(res, status, body, type = 'text/plain') {
  res.writeHead(status, { 'Content-Type': type });
  res.end(body);
}

const server = http.createServer((req, res) => {
  // Only the game on this machine. A web page here could reach the port too:
  // browsers add Origin, and DNS rebinding leaves a non-local Host.
  const local = /^(localhost|127\.0\.0\.1)(:\d+)?$/i.test(req.headers.host || '');
  if (!local || req.headers.origin) return send(res, 403, 'forbidden');
  const url = new URL(req.url, `http://127.0.0.1:${PORT}`);

  if (req.method === 'GET' && url.pathname === '/health') return send(res, 200, 'ok');
  if (req.method === 'GET' && url.pathname === '/replies') {
    const after = Number(url.searchParams.get('after') || 0);
    return send(res, 200, JSON.stringify(replies.filter((r) => r.id > after)), 'application/json');
  }
  if (req.method === 'POST' && url.pathname === '/report') {
    let body = '';
    req.on('data', (c) => {
      body += c;
      if (body.length > 1_000_000) req.destroy();
    });
    req.on('end', () => {
      try {
        const data = JSON.parse(body);
        const dirs = Array.isArray(data.reports) ? data.reports : [];
        const { ok, failed } = acceptReports(dirs, Boolean(data.batch));
        if (failed.length) log('rejected', failed.join('; '));
        send(res, ok ? 200 : 400, ok ? 'ok' : failed.join('\n'));
      } catch (e) {
        send(res, 400, String(e.message || e));
      }
    });
    return;
  }
  send(res, 404, 'not found');
});

server.on('error', (e) => {
  // Another session already owns the port. Keep the MCP side up so this
  // session still starts cleanly; its game reports go to the other session.
  log(`HTTP listener off: ${e.code || e.message}. Is another session running bug-channel on ${PORT}?`);
});
server.listen(PORT, '127.0.0.1', () => log(`listening on 127.0.0.1:${PORT}`));
