# claude-hud extra

Optional. For people who use the [claude-hud](https://github.com/jarrodwatts/claude-hud)
status line plugin. Tested with claude-hud 0.12.0 on Windows.

It adds two things:

- The status line shows which account the session is on: `[Fable 5.2 ◔ medium] │ Work`
- The picker menu shows each account's weekly usage: `31% wk, resets 1d 22h`

Both use options claude-hud already has. No claude-hud file is replaced or patched, and the
rest of your status line stays exactly as you set it up.

Do the steps once, in the **main** account. The picker copies the `statusLine` setting to the
other accounts.

## Account name in the status line

The installer already put `account-name.mjs` in `~/.claude/picker/`. It prints the name of
the account in use, and claude-hud can show the output of a command through its
`--extra-cmd` option.

In `~/.claude/settings.json`, take the `statusLine` command that `/claude-hud:setup` wrote
and add two things: `CLAUDE_HUD_ALLOW_EXTRA_CMD=1` at the front and `--extra-cmd` at the end.
With your own path it looks like this:

```json
{
  "statusLine": {
    "type": "command",
    "command": "CLAUDE_HUD_ALLOW_EXTRA_CMD=1 exec node \"${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/claude-hud/statusline.mjs\" --extra-cmd \"node \\\"C:/Users/you/.claude/picker/account-name.mjs\\\"\""
  }
}
```

The name is shown in claude-hud's normal label style, next to your other segments.

To remove it, take those two additions out of the command again.

## Weekly usage in the picker menu

In `~/.claude/plugins/claude-hud/config.json`, add `externalUsageWritePath` under `display`,
with your own absolute path. Keep whatever else is already in the file:

```json
{
  "display": {
    "externalUsageWritePath": "C:/Users/you/.claude/plugins/claude-hud/usage-snapshot.json"
  }
}
```

This makes claude-hud save your usage to a file, and the picker menu reads it.

`plugins/` is shared between accounts, so one file would be overwritten by whichever account
refreshed last. When this setting is on, the picker therefore writes
`<account folder>/claude-hud.json` for every other account. claude-hud reads that file as a
per-folder override, so that account's usage goes to `<account folder>/usage-snapshot.json`.
Only that one setting is written; other settings in the file are kept.

The numbers are whatever claude-hud saved last while a session of that account was open.

If you don't set `externalUsageWritePath`, the picker leaves claude-hud alone entirely.
