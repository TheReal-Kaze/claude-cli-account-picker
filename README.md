# claude-cli-account-picker

Pick which Claude account to use every time you type `claude` in a terminal.

![The account picker menu in a terminal, listing three accounts with their plan and weekly usage](docs/menu.svg)

Each account keeps its own login, settings and conversations. Your skills, plugins and MCP
servers are set up once, in the main account, and every other account uses them.

Claude Code itself is not patched or changed, so its updates don't break the picker.

## Status

| Shell | State |
| --- | --- |
| Windows PowerShell 5.1 | Used daily by the author |
| Git Bash on Windows | Used daily by the author |
| Command Prompt (`cmd.exe`) | Works through an optional shim (`-Cmd`) |
| bash on Linux / macOS | **Untested.** Written to work with bash 3.2+, but nobody has run it there yet. Please open an issue with what you find. |
| zsh, fish, PowerShell 7 on macOS/Linux | Not supported |

## Requirements

- [Claude Code](https://claude.com/claude-code) installed and `claude` in your PATH
- Node.js in your PATH, for sharing skills, plugins and MCP servers. Without Node the menu
  still works, but nothing is shared.

## Install

Windows (PowerShell):

```powershell
git clone https://github.com/TheReal-Kaze/claude-cli-account-picker
cd claude-cli-account-picker
powershell -ExecutionPolicy Bypass -File install.ps1        # add -Cmd for Command Prompt too
```

Linux, macOS or Git Bash:

```bash
git clone https://github.com/TheReal-Kaze/claude-cli-account-picker
cd claude-cli-account-picker
./install.sh
```

Then open a new terminal and type `claude`.

The installer does three things:

1. Copies `picker/` to `~/.claude/picker/`.
2. Adds one line to your PowerShell profile and one to `~/.bashrc`, each loading the picker.
3. With `-Cmd`, puts `~/.claude/picker/bin` first in your user PATH so Command Prompt finds the shim.

## Using it

- **Arrow keys + Enter**, or press the number. The menu starts on the account you used last.
- **N** logs in to another account. It gets a fresh, empty config folder; log in when Claude asks.
- **Esc** cancels.
- Arguments pass straight through: `claude --resume`, `claude "fix the tests"` and so on.

The menu is skipped, and `claude` behaves as usual, when:

- `CLAUDE_CONFIG_DIR` is already set
- you pass `-p` / `--print`
- input is not a terminal (scripts, pipes)
- you call the program directly (`claude.exe` on Windows, `command claude` in bash)

## How it works

Each shell gets a function named `claude`. Shells run a function before they look for a
program with the same name, so the function runs first, shows the menu, sets
`CLAUDE_CONFIG_DIR` to the chosen account's folder and then starts the real Claude Code.

Where accounts live:

| Account | Folder |
| --- | --- |
| 1 (main) | `~/.claude/` and `~/.claude.json` |
| 2, 3, ... | `~/.claude-acc2/`, `~/.claude-acc3/`, ... (each with its own `.claude.json`) |

Before starting a non-main account, the picker runs `account-share.mjs`, which:

| What | How | Where to change it |
| --- | --- | --- |
| `skills/`, `plugins/` | Linked to the main account's folders (junction on Windows, symlink elsewhere), so there is one copy | Any account |
| Enabled plugins, marketplaces, status line | The `enabledPlugins`, `extraKnownMarketplaces` and `statusLine` keys are copied from the main `settings.json` | Main account. Main wins on every launch |
| MCP servers | The main account's user-level servers, plus its servers for the current project folder, are passed with `--mcp-config` | Main account (`claude mcp add` there) |

Not shared, on purpose:

- **Logins and usage limits.** That is the point of separate accounts.
- **Conversations.** A conversation belongs to the account that made it, so `--resume` only
  lists the current account's sessions.
- **`CLAUDE.md`, `agents/`, `commands/`, `keybindings.json` and the rest of `settings.json`.**
  Each account can have its own.

If an account's `skills/` or `plugins/` folder already has files in it, the picker leaves it
alone and prints a warning. Move those files into the main account's folder, delete the
now-empty folder, and it is linked on the next launch.

### Changing what is shared

Create `~/.claude/picker/config.json`. These are the defaults:

```json
{
  "shareDirs": ["skills", "plugins"],
  "syncSettings": ["enabledPlugins", "extraKnownMarketplaces", "statusLine"],
  "shareMcp": true
}
```

## Starting from your home folder

Claude Code asks "Is this a project you trust?" every time you start it in your home folder.
It never remembers a Yes there, on any account. With extra accounts there is a second
effect: `~/.claude/settings.json` (the main account's settings) is treated as that folder's
project settings, so the prompt also warns about it and those settings get loaded.

Starting inside a project folder avoids both, and trust is remembered there after one Yes
per account. If you tend to type `claude` right after opening a terminal, you can tell the
picker to use another folder whenever you start from home. Put the folder's path, on one
line, in a file named `home-start-dir` inside `~/.claude/picker/`:

```powershell
Set-Content "$HOME\.claude\picker\home-start-dir" "$HOME\work" -NoNewline
```

```bash
printf '%s' "$HOME/work" > ~/.claude/picker/home-start-dir
```

The folder is created if it is missing, and your shell is back in the home folder when
Claude exits. Starts from any other folder are not affected. Delete the file to turn it off.

Sessions started this way belong to that folder, so `--resume` there does not list sessions
you started in the home folder before.

## Weekly usage in the menu and account name in the status line (optional)

If you use the [claude-hud](https://github.com/jarrodwatts/claude-hud) status line, see
[`extras/claude-hud`](extras/claude-hud). It adds the `31% wk, resets 1d 22h` part of the
menu and shows the account's name in the status line.

![After picking an account, the claude-hud status line shows that account's name after the model and project](docs/statusline.svg)

The pictures use example accounts. The usage numbers only appear with this extra installed.

## Limits

- Desktop shortcuts and IDE extensions start Claude Code directly, so they always use account 1.
- The usage shown in the menu is the last value saved while a session of that account was
  open. It is not fetched live.
- In Command Prompt the shim starts PowerShell first, so startup is a little slower.

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall
```

```bash
./install.sh --uninstall
```

This removes the startup lines and the PATH entry. Your account folders stay where they are.
To go back to plain per-account folders, delete the `skills` and `plugins` links inside each
`~/.claude-accN/` (deleting a link does not delete the main account's files) and delete
`~/.claude/picker/`.

## Credits

Built with [Claude Code](https://claude.com/claude-code) (Claude Fable 5.2).

## License

MIT
