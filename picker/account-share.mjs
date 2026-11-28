// Called by the `claude` account picker before it starts Claude on a non-main account:
//   node account-share.mjs <accountDir>
// Makes the account use the main account's skills, plugins and MCP servers.
// Prints the path of an MCP config file to pass as --mcp-config (or nothing).
// Never throws: a failure here must not stop Claude from starting.
//
// Optional ~/.claude/picker/config.json changes what is shared:
//   { "shareDirs": ["skills", "plugins"],
//     "syncSettings": ["enabledPlugins", "extraKnownMarketplaces", "statusLine"],
//     "shareMcp": true }
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const home = os.homedir();
const main = path.join(home, '.claude');
const dir = process.argv[2] && path.resolve(process.argv[2]);
const warn = (m) => process.stderr.write(`  ! picker: ${m}\n`);
const readJson = (f) => JSON.parse(fs.readFileSync(f, 'utf8').replace(/^﻿/, ''));
const samePath = (a, b) => (process.platform === 'win32' ? a.toLowerCase() === b.toLowerCase() : a === b);

if (!dir || samePath(dir, main) || !fs.existsSync(dir)) process.exit(0);

const config = {
  shareDirs: ['skills', 'plugins'],
  syncSettings: ['enabledPlugins', 'extraKnownMarketplaces', 'statusLine'],
  shareMcp: true,
};
try {
  const file = path.join(path.dirname(fileURLToPath(import.meta.url)), 'config.json');
  if (fs.existsSync(file)) Object.assign(config, readJson(file));
} catch (e) { warn(`config.json: ${e.message}`); }

// 1. Folders: link to the main account's (a junction on Windows, a symlink elsewhere).
//    A folder that already holds data is left alone.
for (const name of config.shareDirs) {
  try {
    const src = path.join(main, name), dst = path.join(dir, name);
    fs.mkdirSync(src, { recursive: true });
    const st = fs.lstatSync(dst, { throwIfNoEntry: false });
    if (st?.isSymbolicLink()) continue;                       // already linked
    if (st) {
      if (fs.readdirSync(dst).length) { warn(`${dst} has its own data, not linking it`); continue; }
      fs.rmdirSync(dst);                                      // empty folder -> replace with link
    }
    fs.symlinkSync(src, dst, 'junction');
  } catch (e) { warn(`${name}: ${e.message}`); }
}

// 2. claude-hud, only when the main account already saves a usage snapshot
//    (display.externalUsageWritePath in its claude-hud config, see extras/claude-hud).
//    plugins/ is shared, so every account would write to that same file. Give this account
//    its own: <dir>/claude-hud.json overrides the shared config for this account only.
try {
  const hudConfig = path.join(main, 'plugins', 'claude-hud', 'config.json');
  if (fs.existsSync(hudConfig) && readJson(hudConfig).display?.externalUsageWritePath) {
    const file = path.join(dir, 'claude-hud.json');
    const want = path.join(dir, 'usage-snapshot.json').replace(/\\/g, '/');
    const hud = fs.existsSync(file) ? readJson(file) : {};
    if (hud.display?.externalUsageWritePath !== want) {
      hud.display = { ...(hud.display || {}), externalUsageWritePath: want };
      fs.writeFileSync(file, JSON.stringify(hud, null, 2) + '\n');
    }
  }
} catch (e) { warn(`claude-hud: ${e.message}`); }

// 3. Plugins are switched on in settings.json, so copy those keys from main (main wins).
try {
  const mainFile = path.join(main, 'settings.json');
  if (config.syncSettings.length && fs.existsSync(mainFile)) {
    const mainSet = readJson(mainFile);
    const file = path.join(dir, 'settings.json');
    const set = fs.existsSync(file) ? readJson(file) : {};
    let changed = false;
    for (const key of config.syncSettings) {
      if (mainSet[key] === undefined || JSON.stringify(set[key]) === JSON.stringify(mainSet[key])) continue;
      set[key] = mainSet[key]; changed = true;
    }
    if (changed) fs.writeFileSync(file, JSON.stringify(set, null, 2) + '\n');
  }
} catch (e) { warn(`settings: ${e.message}`); }

// 4. MCP servers: main's user servers + main's servers for the current project folder.
try {
  const stateFile = path.join(home, '.claude.json');
  if (config.shareMcp && fs.existsSync(stateFile)) {
    const state = readJson(stateFile);
    const servers = { ...(state.mcpServers || {}) };
    const norm = (p) => {
      const s = p.replace(/\\/g, '/').replace(/\/+$/, '');
      return process.platform === 'win32' ? s.toLowerCase() : s;
    };
    const cwd = norm(process.cwd());
    for (const [proj, v] of Object.entries(state.projects || {})) {
      if (norm(proj) === cwd) Object.assign(servers, v.mcpServers || {});
    }
    if (Object.keys(servers).length) {
      const out = path.join(dir, 'mcp-shared.json');
      fs.writeFileSync(out, JSON.stringify({ mcpServers: servers }, null, 2) + '\n');
      process.stdout.write(out);
    }
  }
} catch (e) { warn(`mcp: ${e.message}`); }
