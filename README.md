# Finder Quick Actions

Small, readable Quick Actions for the Finder on macOS. Right-click a file, choose
**Quick Actions**, and it's done.

Nothing here uses the network, asks for admin rights or collects anything. Each action
is one short script you can read before you install it.

## Actions

| Action | Works on | What it does |
|---|---|---|
| [Copy Path](actions/copy-path/run.sh) | Any file or folder | Copies the full path of each selected item to the clipboard, one per line |

## Install

You need Apple's command line tools (`xcode-select --install`).

```bash
git clone https://github.com/Slash-ui/finder-quick-actions.git
cd finder-quick-actions
scripts/qa.py install              # everything
scripts/qa.py install copy-path    # or just the ones you want
```

If an action doesn't show up, turn it on in System Settings by searching for
"Extensions" and opening the Finder list.

The installer never replaces a Quick Action it didn't install. To update, run
`git pull` and install again. To remove them, run `scripts/qa.py uninstall`.

## Add your own

See [CONTRIBUTING.md](CONTRIBUTING.md). If you use Claude Code, open it in this folder
and describe the action you want; the skills and agents in `.claude/` know the rules.

## Security

Please report problems privately: see [SECURITY.md](SECURITY.md).

## Licence

[MIT](LICENSE)
