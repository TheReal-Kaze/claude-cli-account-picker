// Used by the `claude` account picker menu:  node account-usage.mjs <accountDir>...
// Prints one line per account dir: the weekly usage claude-hud last saved for it
// ("31% wk, resets 1d 22h"), or an empty line when nothing is known.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const main = path.join(os.homedir(), '.claude');
const dur = (ms) => {
  const h = Math.max(0, Math.round(ms / 3_600_000));
  return h >= 24 ? `${Math.floor(h / 24)}d ${h % 24}h` : `${h}h`;
};
for (const arg of process.argv.slice(2)) {
  let line = '';
  try {
    const dir = path.resolve(arg);
    const file = dir.toLowerCase() === main.toLowerCase()
      ? path.join(main, 'plugins', 'claude-hud', 'usage-snapshot.json')
      : path.join(dir, 'usage-snapshot.json');
    const snap = JSON.parse(fs.readFileSync(file, 'utf8'));
    const used = snap.seven_day?.used_percentage;
    const reset = Date.parse(snap.seven_day?.resets_at);
    if (typeof used === 'number' && reset) {
      line = reset <= Date.now() ? '0% wk (week has reset)' : `${Math.round(used)}% wk, resets ${dur(reset - Date.now())}`;
      const five = snap.five_hour?.used_percentage, fiveReset = Date.parse(snap.five_hour?.resets_at);
      if (typeof five === 'number' && fiveReset > Date.now()) line += ` | ${Math.round(five)}% 5h`;
    }
  } catch {
    // no snapshot yet for this account
  }
  console.log(line);
}
