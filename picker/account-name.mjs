// Prints the name of the Claude account in use. Made for claude-hud's --extra-cmd option,
// which shows the output as one more segment of the status line (see extras/claude-hud).
// Claude Code keeps .claude.json inside CLAUDE_CONFIG_DIR when it is set, otherwise in the home folder.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const home = os.homedir();
const envDir = process.env.CLAUDE_CONFIG_DIR?.trim();
const dir = !envDir ? home : envDir === '~' || envDir.startsWith('~/') ? path.join(home, envDir.slice(1)) : envDir;
try {
  const acc = JSON.parse(fs.readFileSync(path.join(dir, '.claude.json'), 'utf8')).oauthAccount;
  // letters, digits and a few plain characters only, so nothing odd reaches the terminal
  const name = String(acc?.displayName || acc?.emailAddress?.split('@')[0] || '')
    .replace(/[^\p{L}\p{N} ._-]/gu, '')
    .trim()
    .slice(0, 24);
  if (name) console.log(name);
} catch {
  // not logged in or unreadable: print nothing, the segment is left out
}
