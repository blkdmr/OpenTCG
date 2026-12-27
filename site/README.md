# OpenTCG website

Static English pages hosted at <https://blkdmr.github.io/OpenTCG/>. The site preserves the game's purple palette, pixel artwork and BoldPixels font. Python's standard library builds the pages and sitemap; no runtime packages, external fonts, analytics or paid services are required. The only browser script toggles mobile navigation.

## Build and preview

From the repository root:

```sh
python3 scripts/package-itch.py
python3 scripts/build-site.py
python3 scripts/check-site.py
python3 -m http.server 8000 --directory build/pages
```

Open `http://localhost:8000/OpenTCG/` to test the real repository base path. The source archive remains in `release/`; website downloads link to itch.io. Packaging prepares the existing font credit and source screenshots. The website build publishes only selected assets and complete HTML, excluding source fragments and this README.

## Content and metadata

- `index.html` is the homepage and shared head, navigation and footer template.
- `content/*.html` contains the distinct guide content and the 404 message.
- `scripts/build-site.py` holds guide titles/descriptions and generates per-page canonical, social metadata, JSON-LD, breadcrumbs and `sitemap.xml`.
- Features stay on the homepage. Tutorials are grouped in Documentation; there are no separate duplicate Features or Tutorials pages.
- To add an indexable guide, add its fragment and an entry in `PAGES`. The sitemap updates automatically. It intentionally omits `lastmod` rather than reporting every rebuild as a content change.
- Keep factual guide content aligned with the referenced game files and repository docs. The website does not automatically translate Markdown changes into new guide text.
- Keep the generated 404 page out of the sitemap. It uses `noindex,follow` and `/OpenTCG/` asset/navigation paths so it also works for deeply nested missing URLs. A local Python server does not emulate GitHub Pages' custom error response; check an actual missing URL after deployment.

## GitHub Pages deployment

1. In `blkdmr/OpenTCG`, choose **Settings > Pages > Source: GitHub Actions**.
2. Push reviewed changes to `main` or run **Publish OpenTCG website**.
3. The build job packages source, builds `build/pages/OpenTCG`, runs local checks, then uploads that directory.
4. The separate deploy job publishes it to the existing `github-pages` environment. Do not upload `build/pages` itself, or the project path would be doubled.
5. Confirm the homepage, `documentation.html`, `sitemap.xml`, social image and a deliberately missing nested URL on the published site.

The output includes `.nojekyll`. The custom Actions workflow does not use Jekyll. Keep the two-job build/deploy structure to avoid the previously observed Pages artifact-visibility race.

If the repository is renamed or forked, update `BASE`/`REPOSITORY` in `build-site.py`, the expected URLs in `check-site.py`, the homepage's absolute metadata and links, the 404 path prefix, and the preview URLs in `lighthouserc.json`.

## Search Console and Bing verification

Add a **URL-prefix** property for `https://blkdmr.github.io/OpenTCG/` in [Google Search Console](https://search.google.com/search-console). The GitHub-owned `github.io` domain cannot be verified through your own DNS.

Choose **HTML tag** verification. Copy Google's real meta tag into the `<head>` of `site/index.html`, at the `search-engine-verification` comment. Do not use a made-up value. The builder retains it on the homepage and guides. Publish through the normal PR workflow, view the published page source, then click Verify. Keep the tag after verification.

Submit `https://blkdmr.github.io/OpenTCG/sitemap.xml`. Inspect the homepage and guide URLs, run a live test, and request indexing for the main entry points. Use Performance for query/page/country/device trends and Page indexing for exclusions. Core Web Vitals needs enough real-user Chrome data; Lighthouse does not supply field INP or guarantee indexing.

In [Bing Webmaster Tools](https://www.bing.com/webmasters), import the verified Google property if offered, or copy Bing's real `msvalidate.01` meta tag into the same head location. Submit the same sitemap. No verification token or tracking service is preconfigured.

## robots.txt and the domain root

`https://blkdmr.github.io/OpenTCG/robots.txt` cannot control crawling: robots rules apply only at `https://blkdmr.github.io/robots.txt`. This project cannot deploy there. An absent root file returning 404 does not prevent crawling.

If you maintain the separate `blkdmr.github.io` user-site repository, merge these lines into its root `robots.txt` and publish that repository. Preserve any other projects' rules and sitemap declarations:

```text
User-agent: *
Allow: /OpenTCG/

Sitemap: https://blkdmr.github.io/OpenTCG/sitemap.xml
```

The instructions are a root-site configuration example, not a file deployed under the project path. Until then, discover the sitemap through Search Console/Bing and the HTML sitemap link. Check that a future domain-root robots file never disallows `/OpenTCG/`.

## Checks and performance budgets

```sh
python3 scripts/check-site.py
python3 scripts/check-site.py --external
# Optional full HTML standards check; requires the public W3C service to be available:
python3 scripts/check-site.py --validate-html
# Node 22.19+ and Chrome/Chromium are needed only for this check:
npx --yes --package=@lhci/cli@0.18.0 lhci autorun
```

`check-site.py` always checks HTML nesting, unique IDs, heading order, image alt/dimensions, unique titles/descriptions, robots, canonicals, social images, JSON-LD syntax/types/IDs, breadcrumbs, sitemap coverage and local links/fragments/CSS assets. It is a targeted structural checker, not a replacement for the complete Nu HTML validator or Schema.org's validator.

**Check website SEO and performance** runs on relevant PRs, pushes to `main`, manual dispatch and Mondays. It runs three mobile Lighthouse samples per selected page and saves reports as GitHub artifacts for 14 days. Budgets: performance >=91, accessibility/SEO 100, best practices >=95, LCP <=2.5 seconds, CLS <=0.1 and TBT <=200 ms. TBT is a lab responsiveness measure, not INP. Reports stay in Actions; no public temporary Lighthouse storage or external server is used.

Weekly runs also check external links. Manual dispatch can enable external checks or full Nu validation separately. The W3C service had an outage during the initial audit, so full remote validation is opt-in. Failed public checks require inspection; do not silently ignore broken links. The Pages build always runs the deterministic local checks. Configure branch protection to require the SEO check before merging if desired.

## Refresh optimized assets

Optimized assets are committed so deployment needs no image/font conversion dependency. Keep the PNG originals in `docs/screenshots/`. With an existing ImageMagick installation, regenerate the six published screenshots after updating their sources:

```sh
for image in duel menu deck-management deck-filters card-details graveyard; do
  convert "docs/screenshots/$image.png" -define webp:lossless=true "site/assets/optimized/$image.webp"
  convert "docs/screenshots/$image.png" -resize 640x -define webp:lossless=true "site/assets/optimized/$image-640.webp"
done
convert banner.png -resize 1200x400 -background '#140d18' -gravity center -extent 1200x630 site/social-preview.png
convert -background none site/favicon.svg -filter point -resize 256x256 -define webp:lossless=true site/logo.webp
convert -background none site/favicon.svg -filter point -resize 32x32 site/favicon-32.png
convert -background none site/favicon.svg -filter point -resize 180x180 site/apple-touch-icon.png
```

The full-size WebP screenshots are lossless. The 640px versions are resized alternatives. Keep width/height and `srcset` widths aligned if screenshot dimensions change. The social PNG is 1200x630 and reuses the project banner; do not replace it with a screenshot of unrelated artwork.

`assets/BoldPixels.woff` is a compressed copy of `assets/font/BoldPixels.ttf` with the same glyphs and metrics, generated using an already installed FontTools: `font = TTFont(source); font.flavor = "woff"; font.save(destination)`. No font subset or visual redesign is applied. Retain the font attribution copied into `assets/font/README.md`; it links to the original font and CC BY-SA 4.0 license. Rebuild the compressed copy when the upstream font changes.
