<p align="center">
  <a href="https://slashui.com"><picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/logo-slashui-dark.svg">
    <img src=".github/assets/logo-slashui-light.svg" alt="Slash UI" width="200">
  </picture></a>
</p>

<h1 align="center">Finder Quick Actions</h1>

<p align="center">
  <strong>Right-click a file, choose Quick Actions, and it's done.</strong><br>
  Small, readable Quick Actions for the Finder on macOS. Built by <a href="https://slashui.com">Slash UI</a>.
</p>

<p align="center">
  <a href="https://github.com/Slash-ui/finder-quick-actions/actions/workflows/ci.yml"><img src="https://github.com/Slash-ui/finder-quick-actions/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI on main"></a>
  <a href="https://github.com/Slash-ui/finder-quick-actions/actions/workflows/release.yml"><img src="https://github.com/Slash-ui/finder-quick-actions/actions/workflows/release.yml/badge.svg" alt="Release workflow"></a>
  <a href="https://github.com/Slash-ui/finder-quick-actions/actions/workflows/github-code-scanning/codeql"><img src="https://github.com/Slash-ui/finder-quick-actions/actions/workflows/github-code-scanning/codeql/badge.svg?branch=main" alt="CodeQL on main"></a>
  <a href="https://github.com/Slash-ui/finder-quick-actions/releases"><img src="https://img.shields.io/github/v/release/Slash-ui/finder-quick-actions?label=version&amp;color=5F53EF" alt="Latest version"></a>
  <a href="scripts/lint.sh"><img src="https://img.shields.io/badge/security%20scans-gitleaks%20%C2%B7%20zizmor-2EA44F" alt="Security scans: gitleaks, zizmor"></a>
  <a href="CONTRIBUTING.md#commits-and-versions"><img src="https://img.shields.io/badge/commits-Conventional-FE5196?logo=conventionalcommits&amp;logoColor=white" alt="Conventional Commits"></a>
  <br>
  <a href="#install"><img src="https://img.shields.io/badge/macOS-Finder-000000?logo=apple&amp;logoColor=white" alt="macOS Finder"></a>
  <a href="docs/user-guide.md#use-an-action"><img src="https://img.shields.io/badge/Bash-3.2-4EAA25?logo=gnubash&amp;logoColor=white" alt="Bash 3.2"></a>
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Python-3.9%2B-3776AB?logo=python&amp;logoColor=white" alt="Python 3.9 or newer"></a>
  <a href="SECURITY.md#what-to-expect-from-an-action"><img src="https://img.shields.io/badge/network-never-252525" alt="Network: never used"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT%20(logo%20excluded)-lightgrey" alt="Licence: MIT, logo excluded"></a>
</p>

<p align="center">
  <a href="#actions">Actions</a> ·
  <a href="#see-them-work">See them work</a> ·
  <a href="#install">Install</a> ·
  <a href="#uninstall">Uninstall</a> ·
  <a href="https://slash-ui.github.io/finder-quick-actions/">Website</a> ·
  <a href="docs/user-guide.md">User guide</a> ·
  <a href="#add-your-own">Add your own</a> ·
  <a href="#security">Security</a> ·
  <a href="#how-ai-was-used">How AI was used</a>
</p>

---

Nothing here uses the network, asks for admin rights or collects anything. Each action
is one short script you can read before you install it.

## Actions

| Action | Works on | What it does |
|---|---|---|
| [Copy Path](actions/copy-path/run.sh) | Any file or folder | Copies the full path of each selected item to the clipboard, one per line |
| [Copy Relative Path](actions/copy-relative-path/run.sh) | Any file or folder | Copies the path from the top of the Git project, or from your home folder (`~`), otherwise in full |
| [Save New Version](actions/save-new-version/run.sh) | Any file or folder | Makes a numbered copy next to the original: `Quote_v2.docx`, then `Quote_v3.docx` |
| [Zip for Client](actions/zip-for-client/run.sh) | Any file or folder | Makes a zip without `.git`, `node_modules`, `.DS_Store`, `.env` and `.env.*`. It goes by name, so check for other private files yourself |
| [Split PDF](actions/split-pdf/run.sh) | PDFs | Saves each page as its own PDF, in a new folder next to the original |
| [Change Name Case](actions/change-name-case/run.sh) | Any file or folder | Renames to the style you pick: kebab-case, snake_case, camelCase, Title Case and seven more |
| [Add Prefix](actions/add-prefix/run.sh) | Any file or folder | Puts a number, month, year or date in front of each name, or takes one off |
| [Shrink](actions/shrink/run.sh) | Images and PDFs | Saves a smaller copy below 10 MB, below 5 MB or at web size. Images are saved as JPEG |

## See them work

Open one to watch it. The [website](https://slash-ui.github.io/finder-quick-actions/#actions) has
the full recordings, which you can pause.

<details open>
<summary><strong>Copy Relative Path</strong></summary>
<p>Copy Relative Path is chosen for a folder, and the short path it copied is pasted into Spotlight.</p>
<img src=".github/assets/demos/copy-relative-path.gif" alt="Screen recording: Copy Relative Path is chosen for a folder, and the short path it copied is pasted into Spotlight." width="720">
</details>

<details>
<summary><strong>Save New Version</strong></summary>
<p>Brand Kit is copied to Brand Kit_v2, then Quote.docx to Quote_v2.docx and Quote_v3.docx.</p>
<img src=".github/assets/demos/save-new-version.gif" alt="Screen recording: Brand Kit is copied to Brand Kit_v2, then Quote.docx to Quote_v2.docx and Quote_v3.docx." width="720">
</details>

<details>
<summary><strong>Zip for Client</strong></summary>
<p>A website folder with .env, .git and node_modules is zipped. The unzipped copy doesn't have them.</p>
<img src=".github/assets/demos/zip-for-client.gif" alt="Screen recording: A website folder with .env, .git and node_modules is zipped. The unzipped copy doesn't have them." width="720">
</details>

<details>
<summary><strong>Split PDF</strong></summary>
<p>A six-page PDF becomes a folder of six one-page PDFs.</p>
<img src=".github/assets/demos/split-pdf.gif" alt="Screen recording: A six-page PDF becomes a folder of six one-page PDFs." width="720">
</details>

<details>
<summary><strong>Change Name Case</strong></summary>
<p>UPPERCASE is picked from a list, and meeting notes becomes MEETING NOTES. The extension stays the same.</p>
<img src=".github/assets/demos/change-name-case.gif" alt="Screen recording: UPPERCASE is picked from a list, and meeting notes becomes MEETING NOTES. The extension stays the same." width="720">
</details>

<details>
<summary><strong>Add Prefix</strong></summary>
<p>Three photos are selected, Numbers is picked from a list, and their names now start with 01-, 02- and 03-.</p>
<img src=".github/assets/demos/add-prefix.gif" alt="Screen recording: Three photos are selected, Numbers is picked from a list, and their names now start with 01-, 02- and 03-." width="720">
</details>

<details>
<summary><strong>Shrink</strong></summary>
<p>Below 5 MB is picked for a 39.9 MB PDF, and a 4.9 MB copy appears next to it.</p>
<img src=".github/assets/demos/shrink.gif" alt="Screen recording: Below 5 MB is picked for a 39.9 MB PDF, and a 4.9 MB copy appears next to it." width="720">
</details>

## Install

Published versions, with packages to download, a step-by-step guide and security advice,
are on the [releases page](https://github.com/Slash-ui/finder-quick-actions/releases).
The guide is also [in this repository](docs/user-guide.md).

To install from the source instead, you need Apple's command line
tools (`xcode-select --install`).

```bash
git clone https://github.com/Slash-ui/finder-quick-actions.git
cd finder-quick-actions
scripts/qa.py install              # everything
scripts/qa.py install copy-path    # or just the ones you want
```

If an action doesn't show up, turn it on in System Settings by searching for
"Extensions" and opening the Finder list.

The installer never replaces a Quick Action it didn't install. To update, run
`git pull` and install again.

## Uninstall

This works however you installed them:

1. In Finder, choose **Go > Go to Folder**, enter `~/Library/Services` and press Return.
2. Move the action's `.workflow`, such as `Copy Path.workflow`, to the Bin.

Or, from the source folder:

```bash
scripts/qa.py uninstall              # everything
scripts/qa.py uninstall copy-path    # or just the ones you name
```

This removes only the actions from this project, and deletes them straight away instead of
moving them to the Bin. Your own files and other Quick Actions stay as they are.

## Add your own

See [CONTRIBUTING.md](CONTRIBUTING.md). If you use Claude Code, open it in this folder
and describe the action you want; the skills and agents in `.claude/` know the rules.

## Security

Please report problems privately: see [SECURITY.md](SECURITY.md).

## How AI was used

We used AI tools to help create these Quick Actions. Each commit carries the name of the
person who made the change, not the tool's, so there is always someone who answers for it.

## Licence

The code is under the [MIT licence](LICENSE).

**The Slash UI logo is not.** It belongs to Slash UI Pte Ltd (UEN 202601423D), all rights
reserved, and is not for public use. Don't use, copy, change or share it without our
written permission. If you publish your own version of this project, remove the logo first.
