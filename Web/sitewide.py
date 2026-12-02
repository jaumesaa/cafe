#!/usr/bin/env python3
"""Makes the rest of mainlab.es point to Cafe. Runs on the webroot itself (deploy.sh pipes it
to the server), because that built HTML is the site's source of truth.

    python3 sitewide.py <webroot>            applies the changes
    python3 sitewide.py <webroot> --check    only says what it would change

Every change is looked for before it is made, so running it again changes nothing, and a
page whose markup is not what is expected is left alone and reported:

  - the footer of every page lists "Cafe para Mac" under Productos, after AutoLeads;
  - the products page has Cafe as the first of its small tools;
  - the home pages say what the site is to search engines (WebSite, next to Organization).
"""

from __future__ import annotations

import json
import pathlib
import re
import sys

LANGS = {
    "es": {
        "prefix": "",
        "pages": ["index.html", "servicios/index.html", "productos/index.html", "trabajos/index.html", "contacto/index.html"],
        "products": "productos/index.html",
        "cafe": "/cafe/",
        "name": "Cafe para Mac",
        "job": "Mantiene tu Mac despierto el tiempo que elijas, desde la barra de menús. 4,99 €, pago único.",
        "link": "Ver Cafe para Mac",
        "site": {"url": "https://mainlab.es/", "inLanguage": "es"},
    },
    "ca": {
        "prefix": "ca/",
        "pages": ["index.html", "serveis/index.html", "productes/index.html", "treballs/index.html", "contacte/index.html"],
        "products": "productes/index.html",
        "cafe": "/ca/cafe/",
        "name": "Cafe per a Mac",
        "job": "Manté el teu Mac despert el temps que triïs, des de la barra de menús. 4,99 €, pagament únic.",
        "link": "Veure Cafe per a Mac",
        "site": {"url": "https://mainlab.es/ca/", "inLanguage": "ca"},
    },
    "en": {
        "prefix": "en/",
        "pages": ["index.html", "services/index.html", "products/index.html", "work/index.html", "contact/index.html"],
        "products": "products/index.html",
        "cafe": "/en/cafe/",
        "name": "Cafe for Mac",
        "job": "Keeps your Mac awake for as long as you choose, from the menu bar. €4.99, one-time payment.",
        "link": "See Cafe for Mac",
        "site": {"url": "https://mainlab.es/en/", "inLanguage": "en"},
    },
}

FOOTER = "data-astro-cid-6fhkmn26"
TOOLS = "data-astro-cid-64bhdiku"


def footer_link(html: str, lang: dict) -> tuple[str, str]:
    # The contact pages' footer carries a second class.
    footer_at = html.find('<footer class="ftr')
    if footer_at < 0:
        return html, "no footer"
    if f'<a href="{lang["cafe"]}"' in html[footer_at:]:
        return html, ""
    autoleads = re.compile(r'<li ' + FOOTER + r'><a href="https://autoleads\.es[^"]*".*?</li>', re.S)
    found = autoleads.findall(html, footer_at)
    if len(found) != 1:
        return html, "footer without the AutoLeads line"
    item = f'<li {FOOTER}><a href="{lang["cafe"]}" {FOOTER}>{lang["name"]}</a></li>'
    return html.replace(found[0], found[0] + item, 1), "footer link"


def tool_card(html: str, lang: dict) -> tuple[str, str]:
    start = re.search(r'<ul class="tools"[^>]*>', html)
    if not start:
        return html, "no tools list"
    end = html.find("</ul>", start.end())
    if f'href="{lang["cafe"]}"' in html[start.end():end]:
        return html, ""
    card = (
        f'<li class="tool" {TOOLS}><h3 class="tool__name" {TOOLS}>{lang["name"]}</h3>'
        f'<p class="tool__job" {TOOLS}>{lang["job"]}</p>'
        f'<p class="tool__link" {TOOLS}><a href="{lang["cafe"]}" class="lnk tap">{lang["link"]}</a></p></li>'
    )
    return html[: start.end()] + card + html[start.end():], "tool card"


def website_data(html: str, lang: dict) -> tuple[str, str]:
    block = re.search(r'<script type="application/ld\+json">(.*?)</script>', html, re.S)
    if not block:
        return html, "no structured data"
    data = json.loads(block.group(1))
    data = data if isinstance(data, list) else [data]
    if any(entry.get("@type") == "WebSite" for entry in data):
        return html, ""
    data.append({
        "@context": "https://schema.org",
        "@type": "WebSite",
        "@id": "https://mainlab.es/#website",
        "name": "mainlab",
        "url": lang["site"]["url"],
        "inLanguage": lang["site"]["inLanguage"],
        "publisher": {"@id": "https://mainlab.es/#organization"},
    })
    script = '<script type="application/ld+json">' + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "</script>"
    return html[: block.start()] + script + html[block.end():], "WebSite data"


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    if len(args) != 1:
        raise SystemExit(__doc__)
    webroot = pathlib.Path(args[0])

    changed = 0
    for lang in LANGS.values():
        for page in lang["pages"]:
            path = webroot / (lang["prefix"] + page)
            if not path.is_file():
                print(f"  ! {path}: not there, skipped")
                continue
            html = original = path.read_text(encoding="utf-8")
            notes = []
            steps = [footer_link]
            if page == lang["products"]:
                steps.append(tool_card)
            if page == "index.html":
                steps.append(website_data)
            for step in steps:
                html, note = step(html, lang)
                if note:
                    notes.append(note)
            problems = [n for n in notes if n.startswith(("no ", "footer without"))]
            done = [n for n in notes if n not in problems]
            if html != original:
                changed += 1
                if not check:
                    path.write_text(html, encoding="utf-8")
            if done or problems:
                mark = "would add" if check else "added"
                line = f"  {lang['prefix'] + page}: "
                line += f"{mark} {', '.join(done)}" if done else ""
                line += ("; " if done and problems else "") + ("LEFT ALONE: " + ", ".join(problems) if problems else "")
                print(line)
    print(f"  {changed} page(s) {'would change' if check else 'changed'}")


if __name__ == "__main__":
    main()
