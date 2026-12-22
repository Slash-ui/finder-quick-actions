# When an action is missing or does nothing

| What you see | Likely cause | What to do |
|---|---|---|
| Not in the menu | macOS hasn't noticed it yet | `/System/Library/CoreServices/pbs -update`, then relaunch Finder (ask first) |
| Still not in the menu | It's turned off | System Settings, search "Extensions", open the Finder list |
| Shows for some files only | `accepts` is too narrow | `mdls -name kMDItemContentTypeTree <file>` and compare |
| Installer refuses | Another Quick Action has that name | The person renames or removes theirs, or this one gets another name. Never delete it for them |
| Works in Terminal, not in Finder | A tool isn't on the short `PATH`, or the locale is missing | `env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin /bin/bash actions/<slug>/run.sh <file>` |
| "Operation not permitted" | macOS privacy protection for that folder | The person decides whether to allow it in Privacy & Security. Never work round it |

To see the real error, run the bundle with `automator -v -i <file> dist/<Name>.workflow`.
