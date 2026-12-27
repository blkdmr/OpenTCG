#!/usr/bin/env python3
"""Build static Pages HTML and a sitemap without third-party dependencies."""

import html
import json
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "site"
OUTPUT = ROOT / "build/pages/OpenTCG"
BASE = "https://blkdmr.github.io/OpenTCG/"
REPOSITORY = "https://github.com/blkdmr/OpenTCG"
PAGES = {
    "documentation": (
        "OpenTCG Documentation - Godot TCG Framework Guides",
        "Find OpenTCG setup guides, card creation and deck builder tutorials, API documentation and multiplayer requirements for your Godot card game.",
    ),
    "getting-started": (
        "Getting Started with OpenTCG - Godot 4 Card Game Template",
        "Import OpenTCG in Godot 4.7+, play your first offline AI duel, edit a card and find the scenes and settings to customize your card game.",
    ),
    "card-creation": (
        "Create JSON Cards in OpenTCG - Godot Card Game Tutorial",
        "Create a card in OpenTCG with a JSON definition, artwork and combat stats. Learn which effects the Godot card battle system implements and how to extend it.",
    ),
    "deck-builder": (
        "OpenTCG Deck Builder - Create and Save Godot TCG Decks",
        "Use the OpenTCG Godot deck builder to search cards, filter types, edit copy counts and save decks locally. Learn validation and customization points.",
    ),
    "faq": (
        "OpenTCG FAQ - Godot Requirements, Licensing and Multiplayer",
        "Answers about Godot 4.7+, offline AI, GD-Sync multiplayer setup, commercial use, asset licenses and the scope of the OpenTCG card game framework.",
    ),
    "changelog": (
        "OpenTCG Changelog - Framework and Multiplayer Development",
        "Track the OpenTCG development state, shared match sessions, multiplayer integration and the distinction between OpenTCG and Card Framework history.",
    ),
}

if OUTPUT.exists():
    shutil.rmtree(OUTPUT)
OUTPUT.mkdir(parents=True)
for name in ("style.css", "favicon.svg", "favicon-32.png", "apple-touch-icon.png", "logo.webp", "social-preview.png"):
    shutil.copy2(SOURCE / name, OUTPUT / name)
shutil.copytree(SOURCE / "assets/optimized", OUTPUT / "assets/optimized")
shutil.copy2(SOURCE / "assets/BoldPixels.woff", OUTPUT / "assets/BoldPixels.woff")
(OUTPUT / "assets/font").mkdir()
shutil.copy2(SOURCE / "assets/font/README.md", OUTPUT / "assets/font/README.md")
(OUTPUT / ".nojekyll").touch()

home = (SOURCE / "index.html").read_text()
head, rest = home.split('<main id="main">', 1)
_, tail = rest.split("</main>", 1)
home_title = html.unescape(re.search(r"<title>(.*?)</title>", head)[1])
home_description = html.unescape(re.search(r'<meta name="description" content="([^"]+)"', head)[1])
website = {"@type": "WebSite", "@id": BASE + "#website", "url": BASE, "name": "OpenTCG", "inLanguage": "en"}

for slug in ("index", *PAGES, "404"):
    url = BASE if slug == "index" else BASE + slug + ".html"
    title, description = (home_title, home_description) if slug == "index" else PAGES.get(slug, (
        "Page Not Found - OpenTCG", "This OpenTCG page could not be found. Return to the framework homepage or browse the documentation.",
    ))
    page_head = head.replace(html.escape(home_title, quote=True), html.escape(title, quote=True))
    page_head = page_head.replace(html.escape(home_description, quote=True), html.escape(description, quote=True))
    page_head = page_head.replace('href="' + BASE + '"', 'href="' + url + '"')
    page_head = page_head.replace('property="og:url" content="' + BASE + '"', 'property="og:url" content="' + url + '"')
    graph = [website, {
        "@type": "WebPage", "@id": url + "#webpage", "url": url, "name": title,
        "description": description, "inLanguage": "en", "isPartOf": {"@id": BASE + "#website"},
    }]
    if slug == "index":
        content = rest.split("</main>", 1)[0]
        graph[1]["mainEntity"] = {"@id": BASE + "#software"}
        graph.extend([
            {
                "@type": "SoftwareApplication", "@id": BASE + "#software", "name": "OpenTCG",
                "url": BASE, "description": home_description, "applicationCategory": "DeveloperApplication",
                "operatingSystem": "Windows, Linux", "softwareRequirements": "Godot 4.7+ (standard GDScript edition)",
                "license": REPOSITORY + "/blob/main/LICENSE.md", "isAccessibleForFree": True,
                "downloadUrl": "https://blkdmr.itch.io/opentcg", "softwareHelp": BASE + "documentation.html",
                "image": BASE + "social-preview.png", "screenshot": BASE + "assets/optimized/duel.webp",
            },
            {
                "@type": "SoftwareSourceCode", "@id": BASE + "#source", "name": "OpenTCG source code",
                "codeRepository": REPOSITORY, "programmingLanguage": "GDScript", "runtimePlatform": "Godot 4.7+",
                "codeSampleType": "full solution", "license": REPOSITORY + "/blob/main/LICENSE.md",
                "targetProduct": {"@id": BASE + "#software"},
            },
        ])
    else:
        content = (SOURCE / "content" / (slug + ".html")).read_text()
        label = "Page not found" if slug == "404" else re.search(r"<h1[^>]*>(.*?)</h1>", content)[1]
        crumbs = '<nav class="breadcrumbs" aria-label="Breadcrumb"><a href="./">Home</a> / '
        items = [{"@type": "ListItem", "position": 1, "name": "Home", "item": BASE}]
        if slug not in ("documentation", "404"):
            crumbs += '<a href="documentation.html">Documentation</a> / '
            items.append({"@type": "ListItem", "position": 2, "name": "Documentation", "item": BASE + "documentation.html"})
        crumbs += '<span aria-current="page">' + label + "</span></nav>"
        items.append({"@type": "ListItem", "position": len(items) + 1, "name": label, "item": url})
        graph.append({"@type": "BreadcrumbList", "@id": url + "#breadcrumb", "itemListElement": items})
        graph[1]["breadcrumb"] = {"@id": url + "#breadcrumb"}
        content = '<section class="hero"><div class="wrap guide">' + crumbs + content + "</div></section>"
    markup = '<script type="application/ld+json">' + json.dumps({"@context": "https://schema.org", "@graph": graph}, indent=2) + "</script>"
    page = page_head.replace("<!-- structured-data -->", markup) + '<main id="main">' + content + "</main>" + tail
    if slug == "404":
        page = page.replace("index,follow,max-image-preview:large", "noindex,follow")
        page = re.sub(r'(href|src)="(?!https?://|/|#)([^"]+)"', r'\1="/OpenTCG/\2"', page)
    (OUTPUT / (slug + ".html")).write_text(page)

# Omit lastmod rather than assigning a misleading build timestamp to every page.
namespace = "http://www.sitemaps.org/schemas/sitemap/0.9"
ET.register_namespace("", namespace)
sitemap = ET.Element("{" + namespace + "}urlset")
for slug in ("index", *PAGES):
    entry = ET.SubElement(sitemap, "{" + namespace + "}url")
    ET.SubElement(entry, "{" + namespace + "}loc").text = BASE if slug == "index" else BASE + slug + ".html"
ET.ElementTree(sitemap).write(OUTPUT / "sitemap.xml", encoding="utf-8", xml_declaration=True)
print(f"Built {len(PAGES) + 1} indexable pages, 404.html and sitemap.xml in {OUTPUT.relative_to(ROOT)}")
