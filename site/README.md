# OpenTCG website

The homepage, `404.html` and their assets are hand-written files in this directory. The user guide at `/guide/` is generated from the Markdown in `docs/guide/` with [Zensical](https://zensical.org/) (`zensical.toml`); `site/guide/` is build output and is not committed.

The other `.html` files only redirect old addresses to the guide.

## Edit and preview

- Edit `index.html` for the homepage. Edit `docs/guide/*.md` for the guide, and list new pages in `zensical.toml` and `sitemap.xml`.
- Each page contains its own title, description, canonical, social tags, JSON-LD, navigation and footer. Update them in the same file when changing a page.
- Keep image paths relative and preserve the published `/OpenTCG/` base path in absolute URLs. The 404 page uses project-root paths so nested missing URLs can load its assets.
- When adding or removing a page, update `sitemap.xml` and the relevant navigation links. Keep `404.html` out of the sitemap.
- Preserve the existing Google verification tag in `index.html`.

Preview the guide with live reload (from the repository root):

```sh
uvx --from zensical==0.1.8 zensical serve
```

Preview the whole website as published:

```sh
uvx --from zensical==0.1.8 zensical build --strict
python3 -m http.server 8000 --directory site
```

Open `http://localhost:8000/`. A local file server does not emulate GitHub Pages' custom error responses; test a nested missing URL on the published site after deployment.

## Publish on GitHub Pages

Keep **Settings > Pages > Source** set to **GitHub Actions**. After review, push changes to `main`, or run **Publish OpenTCG website** from Actions.

The workflow builds the guide in strict mode (broken links fail the build), uploads `site/` and deploys it in a separate job. It does not package the game or run SEO/Lighthouse checks. The published address is <https://blkdmr.github.io/OpenTCG/>.

No local commands are required to publish changes. From a smartphone, edit a file in GitHub's web editor, create a PR and review it; the same workflow publishes the files after merge.

## Search Console and Bing

Use the URL-prefix property `https://blkdmr.github.io/OpenTCG/` in [Google Search Console](https://search.google.com/search-console). Preserve the real `google-site-verification` meta tag in the homepage head. If verification needs to change, copy the actual tag from Google into that file; do not invent a token.

Submit `https://blkdmr.github.io/OpenTCG/sitemap.xml`. Inspect important pages and monitor indexing, queries and Core Web Vitals. In [Bing Webmaster Tools](https://www.bing.com/webmasters), import the Google property where offered or add Bing's real `msvalidate.01` tag to the homepage head, then submit the same sitemap.

## robots.txt and the domain root

A file at `/OpenTCG/robots.txt` cannot control crawling. Robots rules belong at `https://blkdmr.github.io/robots.txt`, managed through the separate user-site repository. A root file returning 404 does not block crawling.

If adding rules there, preserve other projects' settings and include:

```text
User-agent: *
Allow: /OpenTCG/

Sitemap: https://blkdmr.github.io/OpenTCG/sitemap.xml
```

## Assets

Optimized screenshots, the existing pixel-art logo, social preview and compressed BoldPixels font are already included. Replace or edit the files here when changing the website; publishing requires no conversion tools. Keep image dimensions and `srcset` widths consistent with replacements.

Keep the original PNG screenshots in `assets/screenshots/` committed and published at their existing paths. External sites, including the Godot Asset Library, embed these URLs even though the website uses optimized WebP images.

Retain [the font attribution and license](assets/FONT_LICENSE.md). The font's glyphs and metrics are unchanged; the web copy uses WOFF compression. Game source packaging is separate and does not modify this directory.
