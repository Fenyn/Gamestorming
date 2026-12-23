#!/usr/bin/env node
// Wakes one Claude session when an F1 report arrives. For sessions that cannot
// take channel events: Remote Control and SDK sessions ignore the channel flag.
//
// Run by the SessionStart and Stop hooks with "asyncRewake": exit code 2 wakes
// the session and shows it stderr. Only the session named in
// <inbox>/listener.json listens. Every other session exits at once.
//
// The game posts to PORT (bug_reporter/port in ungilded/project.godot) and shows
// "Sent" only if this process answers. A report saved while nothing listened is
// delivered the next time this starts.

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const INBOX = process.env.F1_INBOX || path.join(ROOT, 'ungilded', '.bug-inbox');
const PORT = Number(process.env.F1_PORT || 8791);
const HANDLED = new Set(['delivered', 'question', 'done']);
// Time for the game's POST to follow the file, so the game still gets its answer.
const POST_GRACE_MS = 3000;

function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch {
    return null;
  }
}

function pending() {
  if (!fs.existsSync(INBOX)) return [];
  return fs
    .readdirSync(INBOX, { withFileTypes: true })
    .filter((e) => e.isDirectory())
    .map((e) => ({ dir: path.join(INBOX, e.name), json: readJson(path.join(INBOX, e.name, 'report.json')) }))
    .filter((r) => r.json && !HANDLED.has(readJson(path.join(r.dir, 'status.json'))?.state))
    .sort((a, b) => a.dir.localeCompare(b.dir));
}

let delivering = false;
function deliver() {
  if (delivering) return;
  const reports = pending();
  if (reports.length === 0) return;
  delivering = true;
  const text = reports.map(({ dir, json }) =>
    [`Report ${json.id}`, `Note: ${json.note || '(no note)'}`, `Scene: ${json.scene}`, `Folder: ${dir}`].join('\n'));
  for (const { dir } of reports) {
    fs.writeFileSync(
      path.join(dir, 'status.json'),
      JSON.stringify({ state: 'delivered', at: new Date().toISOString() }, null, 2));
  }
  fs.writeSync(2, `F1 report from the running game (${reports.length}). Read marked.png or shot.png in each folder.\n\n${text.join('\n\n')}\n`);
  process.exit(2);
}

function claudeAncestor() {
  const script =
    `$id=${process.pid}; while($id){$p=Get-CimInstance Win32_Process -Filter "ProcessId=$id"; ` +
    `if(!$p){break}; if($p.Name -eq 'claude.exe'){$p.ProcessId;break}; $id=$p.ParentProcessId}`;
  try {
    return Number(execFileSync('powershell.exe', ['-NoProfile', '-Command', script], { encoding: 'utf8' }).trim());
  } catch {
    return 0;
  }
}

const hook = JSON.parse(fs.readFileSync(0, 'utf8') || '{}');
const owner = readJson(path.join(INBOX, 'listener.json'));
if (!owner || owner.session_id !== hook.session_id) process.exit(0);

const server = http.createServer((req, res) => {
  const answer = (code, body) => {
    res.writeHead(code, { Connection: 'close' });
    res.end(body);
  };
  const local = /^(localhost|127\.0\.0\.1)(:\d+)?$/i.test(req.headers.host || '');
  if (!local || req.headers.origin) return answer(403, 'forbidden');
  if (req.method === 'GET' && req.url.startsWith('/replies')) return answer(200, '[]');
  if (req.method === 'GET' && req.url === '/health') return answer(200, 'ok');
  if (req.method !== 'POST' || req.url !== '/report') return answer(404, 'not found');
  req.resume();
  req.on('end', () => {
    if (pending().length === 0) return answer(400, 'no new report in the inbox');
    res.on('finish', () => setTimeout(deliver, 100));
    answer(200, 'ok');
  });
});

// The port is the lock: a listener is already running.
server.on('error', () => process.exit(0));
server.listen(PORT, '127.0.0.1', () => {
  deliver();
  let timer = null;
  fs.watch(INBOX, { recursive: true }, () => {
    clearTimeout(timer);
    timer = setTimeout(deliver, POST_GRACE_MS);
  });
  // Do not answer the game after the session has gone.
  const claude = claudeAncestor();
  if (claude) {
    setInterval(() => {
      try {
        process.kill(claude, 0);
      } catch {
        process.exit(0);
      }
    }, 2000);
  }
});
