#!/usr/bin/env python3
"""Check generated HTML, SEO metadata, structured data, sitemap and local links."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from html.parser import HTMLParser
import json
from pathlib import Path
import re
from urllib.parse import unquote, urljoin, urlsplit
import urllib.request
import xml.etree.ElementTree as ET

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--external", action="store_true", help="Also check public HTTP links (requires network access).")
parser.add_argument("--validate-html", action="store_true", help="Also submit pages to the public W3C Nu HTML checker.")
args = parser.parse_args()
ROOT = Path(__file__).resolve().parents[1] / "build/pages/OpenTCG"
BASE = "https://blkdmr.github.io/OpenTCG/"
VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"}


class Page(HTMLParser):
    def __init__(self, path):
        super().__init__(convert_charrefs=True)
        self.path = path
        self.elements = []
        self.stack = []
        self.doctype = False
        self.feed(path.read_text())
        self.close()
        assert not self.stack, f"Unclosed HTML elements in {path}"

    def handle_decl(self, decl):
        self.doctype = decl.lower() == "doctype html"

    def handle_starttag(self, tag, attrs):
        assert len(attrs) == len(dict(attrs)), f"Duplicate attribute in {self.path}: {tag}"
        element = {"tag": tag, "attrs": dict(attrs), "text": ""}
        self.elements.append(element)
        if tag not in VOID:
            self.stack.append(element)

    def handle_endtag(self, tag):
        assert self.stack and self.stack[-1]["tag"] == tag, f"Mismatched closing tag in {self.path}: {tag}"
        self.stack.pop()

    def handle_data(self, data):
        for element in self.stack:
            element["text"] += data


pages = {path.name: Page(path) for path in sorted(ROOT.glob("*.html"))}
titles = set()
descriptions = set()
canonicals = set()
external = set()
checked_links = 0
for name, page in pages.items():
    url = BASE if name == "index.html" else BASE + name
    assert page.doctype, f"Missing HTML5 doctype: {name}"
    tags = page.elements
    assert [e["attrs"].get("lang") for e in tags if e["tag"] == "html"] == ["en"], name
    for tag in ("head", "body", "main", "h1", "title"):
        assert sum(e["tag"] == tag for e in tags) == 1, f"Expected one {tag}: {name}"
    title = next(e["text"].strip() for e in tags if e["tag"] == "title")
    assert title and title not in titles, f"Missing or duplicate title: {name}"
    titles.add(title)
    meta = {}
    for e in tags:
        if e["tag"] == "meta" and ("name" in e["attrs"] or "property" in e["attrs"]):
            key = e["attrs"].get("name", e["attrs"].get("property"))
            assert key not in meta, f"Duplicate meta {key}: {name}"
            meta[key] = e["attrs"].get("content", "")
    for key in ("description", "viewport", "robots", "og:title", "og:description", "og:url", "og:image", "og:image:alt", "twitter:card", "twitter:title", "twitter:description", "twitter:image", "twitter:image:alt"):
        assert meta.get(key), f"Missing {key}: {name}"
    assert meta["description"] not in descriptions, f"Duplicate description: {name}"
    descriptions.add(meta["description"])
    assert meta["og:url"] == url, f"Incorrect Open Graph URL: {name}"
    assert meta["twitter:card"] == "summary_large_image", name
    for key in ("og:image", "twitter:image"):
        assert meta[key].startswith(BASE), f"Social image must use the absolute project URL: {name}"
        assert (ROOT / meta[key][len(BASE):]).is_file(), f"Missing social image: {name}"
    assert ("noindex" in meta["robots"]) == (name == "404.html"), f"Wrong indexing directive: {name}"
    links = [e["attrs"].get("href") for e in tags if e["tag"] == "link" and e["attrs"].get("rel") == "canonical"]
    assert links == [url], f"Incorrect canonical: {name}"
    if name != "404.html":
        canonicals.add(url)
    ids = [e["attrs"]["id"] for e in tags if "id" in e["attrs"]]
    assert len(ids) == len(set(ids)), f"Duplicate HTML ID: {name}"
    level = 0
    for e in tags:
        if re.fullmatch("h[1-6]", e["tag"]):
            current = int(e["tag"][1])
            assert current <= level + 1, f"Skipped heading level: {name}"
            level = current
        if e["tag"] == "img":
            assert all(key in e["attrs"] for key in ("alt", "width", "height")), f"Image missing alt or dimensions: {name}"
    graphs = [json.loads(e["text"]) for e in tags if e["tag"] == "script" and e["attrs"].get("type") == "application/ld+json"]
    assert len(graphs) == 1 and graphs[0]["@context"] == "https://schema.org", f"Invalid JSON-LD: {name}"
    nodes = graphs[0]["@graph"]
    by_id = {node["@id"]: node for node in nodes}
    assert len(by_id) == len(nodes), f"Duplicate JSON-LD ID: {name}"
    types = {node["@type"] for node in nodes}
    assert {"WebSite", "WebPage"} <= types, name
    assert {"SoftwareApplication", "SoftwareSourceCode"} <= types if name == "index.html" else "BreadcrumbList" in types, name
    for node in nodes:
        assert "aggregateRating" not in node and "review" not in node, f"Unverified rating: {name}"
        if node["@type"] == "BreadcrumbList":
            items = node["itemListElement"]
            assert [item["position"] for item in items] == list(range(1, len(items) + 1)), name
            assert items[-1]["item"] == url, name
    references = []
    for e in tags:
        for key in ("href", "src"):
            if e["attrs"].get(key):
                references.append(e["attrs"][key])
        if "srcset" in e["attrs"]:
            references.extend(item.strip().split()[0] for item in e["attrs"]["srcset"].split(","))
    for reference in references:
        resolved = urljoin(url, reference)
        target = urlsplit(resolved)
        if target.scheme not in ("http", "https"):
            continue
        if target.netloc != "blkdmr.github.io":
            external.add(resolved.split("#")[0])
            continue
        assert target.path.startswith("/OpenTCG/"), f"Link escapes the project path: {name}: {reference}"
        relative = unquote(target.path[len("/OpenTCG/"):]) or "index.html"
        path = ROOT / relative
        if path.is_dir():
            path = path / "index.html"
        assert path.is_file(), f"Broken local link: {name}: {reference}"
        if target.fragment:
            target_page = pages[path.name]
            assert any(e["attrs"].get("id") == unquote(target.fragment) for e in target_page.elements), f"Broken anchor: {name}: {reference}"
        checked_links += 1
    if args.validate_html:
        request = urllib.request.Request("https://validator.w3.org/nu/?out=json", data=page.path.read_bytes(), headers={"Content-Type": "text/html; charset=utf-8", "User-Agent": "OpenTCG-site-check"})
        with urllib.request.urlopen(request, timeout=60) as response:
            messages = json.load(response)["messages"]
        errors = [message for message in messages if message["type"] == "error"]
        assert not errors, f"Nu HTML errors in {name}: {errors}"

for reference in re.findall(r'url\("?([^"\)]+)"?\)', (ROOT / "style.css").read_text()):
    assert (ROOT / reference).is_file(), f"Missing CSS resource: {reference}"
namespace = {"s": "http://www.sitemaps.org/schemas/sitemap/0.9"}
locations = [e.text for e in ET.parse(ROOT / "sitemap.xml").findall("s:url/s:loc", namespace)]
assert len(locations) == len(set(locations)), "Duplicate sitemap URL"
assert set(locations) == canonicals, "Sitemap must contain exactly the indexable canonical URLs"
assert not (ROOT / "content").exists() and not (ROOT / "README.md").exists(), "Source content must not be published"

if args.external:
    def check_external(url):
        request = urllib.request.Request(url, headers={"User-Agent": "OpenTCG-link-check (+https://github.com/blkdmr/OpenTCG)"})
        with urllib.request.urlopen(request, timeout=30) as response:
            assert response.status == 200, f"External link returned {response.status}: {url}"
        return url

    with ThreadPoolExecutor(max_workers=4) as executor:
        for url in executor.map(check_external, sorted(external)):
            print("OK " + url)

print(f"Passed: {len(pages)} HTML pages, {len(canonicals)} sitemap URLs, {checked_links} local links, metadata and JSON-LD checks.")
