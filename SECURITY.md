# Security

## Report a problem

Please [report it privately on GitHub](https://github.com/Slash-ui/finder-quick-actions/security/advisories/new),
not in a public issue. Say which action, your macOS version and how to make it happen.

Fixes go into the latest release only.

## What to expect from an action

An action runs as you, on the files you select. A file's name and contents can come from
a stranger, so every action treats them as untrusted. Actions never:

- use the network
- ask for admin rights
- run text as code, or hide what they run
- delete folders, or replace a file without being asked
- switch off a macOS protection

`scripts/qa.py validate` catches common breaches and a person reads every script before
it is merged. A pattern check can't prove a script is safe, so please read one before
you install it.
