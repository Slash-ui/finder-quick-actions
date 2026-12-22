#!/usr/bin/env python3
"""Build the website from site/ and the actions, for the version in VERSION.

    scripts/website.py        write dist/site; open dist/site/index.html to look

The release publishes it to GitHub Pages. It is plain HTML and CSS: no scripts,
no trackers and nothing loaded from another site.
"""
import shutil
import sys
from html import escape

import qa

KINDS = {"public.item": "any file or folder", "public.folder": "folders", "public.image": "images",
         "public.movie": "videos", "public.audio": "audio", "com.adobe.pdf": "PDFs"}


def demo(slug, name):
    """The action's screen recording, if site/demos has one. It plays only when asked to."""
    if not (qa.ROOT / f"site/demos/{slug}.mp4").is_file():
        return ""
    return (f'<video controls muted playsinline preload="metadata" width="1280" height="1016" '
            f'poster="demos/{slug}.jpg" src="demos/{slug}.mp4" '
            f'aria-label="Screen recording, without sound: {name} used in Finder"></video>\n        ')


def card(folder, meta, version, only):
    works_on = ", ".join(KINDS.get(kind, kind) for kind in meta["accepts"])
    link = escape(qa.download_url(version, f"{folder.name}-{version}.zip"))
    name = escape(meta["name"])
    script = escape((folder / "run.sh").read_text("utf-8").strip())
    return f"""      <article class="card">
        <div>{demo(folder.name, name)}<h3>{name}</h3>
        <p>{escape(meta['description'])}</p>
        <p class="small">Works on {escape(works_on)}</p>
        <p><a href="{link}">Download {name}</a></p></div>
        <details{" open" if only else ""}><summary>Read the script</summary>
        <pre tabindex="0" aria-label="The {name} script"><code>{script}</code></pre></details>
      </article>"""


def page(actions, version):
    menu = "".join(f'<span{" class=chosen" if folder.name == "copy-path" else ""}>{escape(meta["name"])}</span>'
                   for folder, meta in actions[:5])
    values = {
        "VERSION": version,
        "REPO": qa.REPO_URL,
        "RELEASE": f"{qa.REPO_URL}/releases/tag/v{version}",
        "BUNDLE": qa.download_url(version, f"finder-quick-actions-{version}.zip"),
        "SUMS": qa.download_url(version, "SHA256SUMS"),
        "EXAMPLE": escape(actions[0][1]["name"]),
        "MENU": menu,
        "CARDS": "\n".join(card(folder, meta, version, len(actions) == 1) for folder, meta in actions),
    }
    text = (qa.ROOT / "site/index.html").read_text("utf-8")
    for key, value in values.items():
        text = text.replace("{{" + key + "}}", value)
    return text


def build(out):
    version = (qa.ROOT / "VERSION").read_text("utf-8").strip()
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(qa.ROOT / "site", out, ignore=shutil.ignore_patterns(".DS_Store"))
    (out / "index.html").write_text(page(qa.load([]), version), "utf-8")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        sys.exit(__doc__)
    build(qa.ROOT / "dist/site")
    print("dist/site/index.html")
