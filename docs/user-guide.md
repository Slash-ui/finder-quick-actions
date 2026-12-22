## Finder Quick Actions {{VERSION}}: user guide

Small Quick Actions for the Finder on macOS. Right-click a file, choose **Quick
Actions**, and it's done. For a quick introduction, see the
[website](https://slash-ui.github.io/finder-quick-actions/).

### What's included

| Action | Works on file types | What it does | Download |
|---|---|---|---|
{{ACTIONS}}

Each download on the release page is one of these:

| File | What it is |
|---|---|
| [`finder-quick-actions-{{VERSION}}.zip`]({{DOWNLOADS}}/finder-quick-actions-{{VERSION}}.zip) | Every action, this guide and the licence |
| `<action>-{{VERSION}}.zip` | One action, this guide and the licence |
| [`SHA256SUMS`]({{DOWNLOADS}}/SHA256SUMS) | A fingerprint (checksum) of each zip, to check your download |

"Source code" is added by GitHub. You only need it to read or build the source.

### Before you install

1. **Read the script.** An action runs as you, so it can reach what you can reach. Each
   script is short: open `actions/<action>/run.sh` in the
   [source for this version](https://github.com/Slash-ui/finder-quick-actions/tree/v{{VERSION}}/actions).
2. **Download only from the
   [official releases page](https://github.com/Slash-ui/finder-quick-actions/releases).**
   Don't install a copy that someone sent you.
3. **Check the download.** Do this before you unzip it. Put the zip and `SHA256SUMS` in
   Downloads, then open Terminal and run:

   ```bash
   cd ~/Downloads
   shasum -a 256 --ignore-missing -c SHA256SUMS
   ```

   Each zip should say `OK`. If one says `FAILED`, delete it and don't install it. If
   Safari unzipped the file for you, turn off "Open safe files after downloading" in
   Safari's settings and download it again.
4. **Check where it was built (recommended).** A checksum shows the file arrived intact,
   not who made it. With the [GitHub CLI](https://cli.github.com) installed and signed in:

   ```bash
   gh attestation verify finder-quick-actions-{{VERSION}}.zip --repo Slash-ui/finder-quick-actions
   ```

   This confirms that this repository's release process built the file. It doesn't
   prove that the script is safe, so still read it.

### Install from the download

1. Double-click the zip to unzip it.
2. Open the new folder and double-click an action, such as `Copy Path.workflow`.
3. When macOS asks, choose **Install**.
4. In Finder, right-click a file and open **Quick Actions**. The action is in the list.

The actions aren't signed or notarised by Apple, so macOS may warn you or refuse to open
one. Don't turn off Gatekeeper or any other macOS protection. Install from the source
instead.

### Install from the source

This builds the actions on your own Mac from the scripts you can read.

1. Open Terminal and install Apple's command line tools, if you don't have them:

   ```bash
   xcode-select --install
   ```

2. Get this version of the source:

   ```bash
   git clone --branch v{{VERSION}} --depth 1 https://github.com/Slash-ui/finder-quick-actions.git
   cd finder-quick-actions
   ```

3. Read the scripts in `actions/`, then install:

   ```bash
   scripts/qa.py install              # every action
   scripts/qa.py install copy-path    # or only the ones you name
   ```

The installer never replaces a Quick Action that came from somewhere else.

### Use an action

1. In Finder, select one or more files or folders.
2. Right-click the selection, choose **Quick Actions**, then the action.
3. If a list opens, pick what you want. Cancel changes nothing.
4. For Copy Path and Copy Relative Path, paste with Command-V. You get one path per line.

If an action can't finish something, it shows a message that says which file and why.

The actions run in `/bin/bash`, which comes with macOS. They work the same whether your
Terminal uses Bash or zsh.

### Good to know before you start

- **Renaming changes the original.** Change Name Case and Add Prefix rename the items you
  select, and Undo (Command-Z) may not bring the old names back. Try them on a copy first.
- **Everything else leaves the original alone** and saves a new file or folder next to it.
- **Signed PDFs:** a PDF made by Split PDF or Shrink no longer has a valid digital
  signature. Keep the original.
- **Shrink saves images as JPEG.** See-through areas turn white, and some detail is lost.
- **Zip for Client goes by name only.** It leaves out `.git`, `node_modules`, `.DS_Store`,
  `.env` and `.env.*`. It can't tell whether another file holds something private, so check
  the zip before you send it.

### If an action is missing

1. Open System Settings, search for "Extensions" and open the Finder list.
2. Turn the action on.
3. If it still isn't there, sign out of your Mac and back in.

### Update or remove

- **Update:** follow the same install steps with the newer version.
- **Remove:** in Finder, choose Go > Go to Folder, enter `~/Library/Services`, and move
  the action's `.workflow` to the Trash. If you still have the source,
  `scripts/qa.py uninstall` does the same.

### Stay safe

- If macOS asks for access to a folder, allow it only if you expected the action to use
  that folder.
- Our actions never ask for your password or admin rights. If one does, cancel and report it.
- Try a new action on a copy of a file first.
- Copy Path and Copy Relative Path put file paths on your clipboard. They can
  include your user name and folder names, so check before you paste them in public.
- On a work Mac, check your organisation's rules before you install.
- Report a security problem
  [privately](https://github.com/Slash-ui/finder-quick-actions/security/advisories/new),
  not in a public issue.

### How AI was used

We used AI tools to help create these Quick Actions. We say so here, and we don't list an
AI tool as a commit author or co-author. Each commit carries the name of the person who
made the change, so there is always someone who answers for it.

### Licence

The code is under the
[MIT licence](https://github.com/Slash-ui/finder-quick-actions/blob/v{{VERSION}}/LICENSE). The
software comes as is, without warranty.

**The Slash UI logo is not covered by that licence.** It belongs to Slash UI Pte Ltd
(UEN 202601423D), all rights reserved, and is not for public use. Don't use, copy, change
or share it without our written permission.
