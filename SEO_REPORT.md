# OpenTCG SEO audit and implementation report

Audit date: 2026-12-27. Website: <https://blkdmr.github.io/OpenTCG/>. Repository: <https://github.com/blkdmr/OpenTCG>. Audience: international Godot/card-game developers; all public copy is English.

## 1. Initial situation

The published homepage returned HTTP 200. It already had an English HTML language attribute, a descriptive title and meta description, basic Open Graph tags, SVG favicon, semantic header/nav/main/section/footer elements, one H1, ordered H2/H3 headings, a skip link, focus styles, responsive navigation, image dimensions, lazy loading below the hero, reduced-motion support and a locally preloaded font. Those facilities were retained and extended.

GitHub's Pages API confirmed Actions-based publishing, HTTPS enforcement and no custom domain. The existing separate build/deploy jobs were appropriate. However, the latest Pages run [51828080518](https://github.com/blkdmr/OpenTCG/actions/runs/51828080518) failed during packaging at commit `8f5ac7e`. The last successful deployment was [51392131328](https://github.com/blkdmr/OpenTCG/actions/runs/51392131328), at `31075b1`. This explains why the published site's feature descriptions lagged behind the current source.

The repository About section already pointed to the correct website and had 17 relevant topics. README already described Godot 4.7+, the deck editor, offline AI and implemented multiplayer with explicit cloud-validation limitations. No artificial ratings, statistics or testimonials were present or added.

## 2. Problems found

| Priority | Finding | Effect |
| --- | --- | --- |
| P0 | Packaging listed a nonexistent root `MULTIPLAYER.md`; the actual guide is included through `docs/` | Every Pages build failed before uploading the artifact |
| P1 | Homepage GitHub links and site maintenance instructions still used `card-game-template` | Avoidable GitHub redirects and incorrect deployment guidance |
| P1 | The old absolute Open Graph image URL returned HTTP 404 | Broken social preview |
| P1 | No canonical, sitemap, JSON-LD, `og:url` or Twitter large-image metadata | Incomplete discovery and sharing signals |
| P1 | Site described multiplayer as unimplemented and claimed no third-party dependencies without distinguishing online mode | Conflict with current code and README |
| P2 | Only the homepage was published; documentation stayed on GitHub | Setup/tutorial queries had no useful website landing pages |
| P2 | Large TTF and full-resolution PNG screenshots | Avoidable transfer, particularly on mobile |
| P2 | Inline links relied on color to distinguish them from surrounding text | Lighthouse accessibility score 95 |
| P2 | No project-specific 404 page or SEO regression checks | Weak recovery from stale links and no metadata/link budget enforcement |
| Constraint | Host-root `/robots.txt` returned 404 | No blocking rules observed; a project-subdirectory robots file would have no effect |

Indexing, rankings, organic traffic, downloads and real-user Core Web Vitals could not be established without the owner's Search Console/platform statistics. An HTTP 200 response or a Lighthouse SEO score is not proof of indexing.

## 3. Implemented changes

### Deployment and technical SEO

- Removed the invalid root packaging entry. `docs/MULTIPLAYER.md` remains included by the existing docs traversal.
- Preserved GitHub Pages and the two-job deployment structure. The build now generates and validates `build/pages/OpenTCG`, and uploads its contents as the Pages artifact.
- Added a Python standard-library builder: no Jekyll migration, runtime framework or build package dependency.
- Added unique English titles/descriptions, absolute self-canonicals, explicit robots directives, social metadata and JSON-LD to generated pages.
- Generate the sitemap from the registered indexable pages on every build. No invented `lastmod`, priority or change-frequency values are assigned.
- Keep source fragments and the maintenance README out of the public artifact. Include `.nojekyll`, sitemap, optimized assets and font attribution.
- Add `404.html` with `noindex,follow`, recovery links and project-root asset/navigation paths for nested missing URLs. It is excluded from the sitemap.
- Keep `/OpenTCG/` compatibility and correct the old repository links. Retain the existing valid HTML semantics, language, skip link and heading hierarchy.
- Add PNG favicon and Apple touch icon using the existing pixel-art mark.

A project-level `robots.txt` was deliberately not deployed: Google reads it at the host root, not `/OpenTCG/robots.txt`. The separate root-site procedure and a usable configuration example are in [site/README.md](site/README.md#robotstxt-and-the-domain-root). That file must be merged into the user-site repository's actual root rules, preserving other projects. This follows [Google's robots.txt location rules](https://developers.google.com/search/docs/crawling-indexing/robots/create-robots-txt). No root-domain repository or external platform settings were changed.

### On-page content and useful landing pages

| Published URL beneath `/OpenTCG/` | Purpose and source |
| --- | --- |
| `/` | Framework overview, verified features, screenshots and download/source calls to action |
| `documentation.html` | Guide hub, architecture boundaries, API and testing references |
| `getting-started.html` | Godot import, first offline duel and practical customization steps, adapted from `docs/GETTING_STARTED.md` |
| `card-creation.html` | Original Scout JSON walkthrough using the existing unit rules and artwork paths |
| `deck-builder.html` | Search, filters, editing, validation and local saves, checked against `game/decks/` |
| `faq.html` | Godot requirement, commercial use, separate licenses, offline operation and multiplayer limitations |
| `changelog.html` | Current development overview, clearly separated from upstream Card Framework version history |

Features remain on the homepage, and tutorials are organized by the documentation hub. Separate thin Features/Tutorials pages were unnecessary. Each guide has distinct content, metadata, canonical and internal links. The homepage, header/footer and repository README now make the guides discoverable.

The copy naturally covers Godot card game framework, Godot TCG framework, Godot 4 card game template, open-source TCG framework, Godot trading card game, Godot card battle system, Godot deck builder and GDScript card game template. It does not repeat every keyword on every page.

Verified claims include the JSON factory paths, three AI implementations, deck search/type filters, `user://decks.json`, minimum deck size of opening hand plus one draw, resources/units/direct-damage spells, shared sessions and GD-Sync integration. The website's Bolt example now uses its actual `../src/bolt.svg` path. New JSON fields are explicitly distinguished from implemented mechanics. No game code was changed.

### Structured data and social sharing

- Homepage: linked `WebSite`, `WebPage`, `SoftwareApplication` and `SoftwareSourceCode` entities.
- Guides: `WebSite`, `WebPage` and `BreadcrumbList`, matching visible breadcrumbs.
- Only verified requirements, repository/download URLs and framework license are included; no invented software release number, reviews, ratings, download counts or performance claims.
- Local checks validate JSON syntax, expected types, entity IDs and breadcrumb sequence. A separate audit checked 155 property occurrences against the current official [Schema.org vocabulary](https://schema.org/version/latest/schemaorg-current-https.jsonld), including type existence and property domains; all passed. This is not a claim that Google's hosted Rich Results Test was run.
- Google's SoftwareApplication rich-result requirements include an offer price and a genuine rating or review. Those are not supplied as marketing data, so **software-app rich-result eligibility is not claimed**. Schema.org validity is separate from Google eligibility. Breadcrumbs can be tested after deployment; display is never guaranteed. See [Google's software-app requirements](https://developers.google.com/search/docs/appearance/structured-data/software-app).
- Add Open Graph URL/site/locale/image metadata and Twitter large-image cards to every page. All social image URLs are absolute HTTPS project URLs.
- Reuse the existing banner as a 1200x630 PNG, with descriptive social alt text. This gives Discord, Reddit and other Open Graph consumers a conventional preview without WebP-only crawler assumptions. Actual platform preview caches must be rechecked after deployment; no posts were published.

### Performance and accessibility

- Use lossless WebP for full-size screenshots, with 640px responsive alternatives. Preserve original PNGs in the repository.
- Preserve eager/high-priority loading for the hero screenshot and existing lazy/async loading below it, with explicit dimensions.
- Rasterize the existing logo for page display while retaining the SVG favicon source.
- Compress the same BoldPixels font to WOFF using already installed FontTools. Glyphs, metrics, visual identity and attribution are preserved. No converter is required in CI or at runtime.
- Underline links embedded in prose and callouts. Preserve colors, layout, pixel typography, screenshots and mobile menu behavior.
- Publish only referenced asset groups; do not copy unrelated example screenshots, source archives or the unused TTF into the website artifact.

GitHub Pages controls HTTP compression and cache headers. No ineffective `.htaccess`, custom-header file or CDN service was added. Critical CSS is already small; a JavaScript framework, font provider, service worker, AVIF pipeline or additional minifier was not justified.

## 4. Files created and modified

Modified:

- `.github/workflows/pages.yml`: build/check the complete generated artifact before deployment.
- `.gitignore`: ignore local Lighthouse output.
- `README.md`: add the public documentation/tutorial link and clarify the SDK requirement for fresh clones.
- `scripts/package-itch.py`: fix the missing file that blocked Pages.
- `site/index.html`: metadata, verified copy, source/docs links and responsive images.
- `site/style.css`: compressed font, accessible links and guide styling using the existing design.
- `site/README.md`: current build/deploy, verification, robots and maintenance procedures.

Created:

- `scripts/build-site.py`, `scripts/check-site.py`.
- `.github/workflows/seo.yml`, `lighthouserc.json`.
- `site/content/documentation.html`, `getting-started.html`, `card-creation.html`, `deck-builder.html`, `faq.html`, `changelog.html`, `404.html`.
- `site/assets/optimized/{duel,menu,deck-management,deck-filters,card-details,graveyard}.webp` and each corresponding `-640.webp` file.
- `site/assets/BoldPixels.woff`, `site/logo.webp`, `site/social-preview.png`, `site/favicon-32.png`, `site/apple-touch-icon.png`.
- `SEO_REPORT.md`.

Generated and excluded from Git: `build/pages/OpenTCG/`, including eight complete HTML documents, sitemap and assets; `.lighthouseci/` and `build/lighthouse-reports/`. The public artifact has 30 files and approximately 1.15 MB before HTTP compression. The source archive stays outside the Pages artifact.

## 5. Measurements and validation

### Comparable Lighthouse measurements

Three mobile runs per measured URL; medians shown. Both baseline and updated site were served locally beneath `/OpenTCG/` using Python's HTTP server. Lighthouse 13.9.0, Lighthouse CI 0.18.0, installed Brave 159 headless, same machine and default mobile emulation. These are **local lab measurements**, not production PageSpeed/CrUX results. The production PageSpeed Insights API returned HTTP 429; no production score is invented.

| Homepage metric | Before | After |
| --- | ---: | ---: |
| Performance | 100 | 100 |
| Accessibility | 95 | 100 |
| Best practices | 100 | 100 |
| SEO | 100 | 100 |
| LCP | 0.902 s | 0.901 s |
| CLS | 0 | 0 |
| Total Blocking Time | 0 ms | 0 ms |
| Lighthouse total-byte-weight | 958,345 bytes | 427,679 bytes |

The measurable improvement is accessibility and **530,666 fewer transferred bytes (55.4%)**. LCP was already good in this test, so the sub-millisecond median difference is not meaningful. Lighthouse SEO was already 100 despite the missing sitemap/canonical and broken social image: the score does not cover the whole audit.

| New page | Performance / Accessibility / Best practices / SEO | Median LCP | CLS / TBT |
| --- | --- | ---: | --- |
| Card creation | 100 / 100 / 100 / 100 | 0.901 s | 0 / 0 ms |
| Deck builder | 100 / 100 / 100 / 100 | 1.501 s | 0 / 0 ms |

Asset measurements: full-size published screenshots total 846,807 bytes as PNG versus 441,810 bytes as WebP (-47.8%). Font: 158,244 bytes TTF versus 33,796 bytes WOFF (-78.6%). Responsive variants allow smaller mobile resources without forcing the full-size files.

INP was not measured as a field metric. TBT is a lab responsiveness measure, not a substitute value for INP. Search Console's [Core Web Vitals report](https://support.google.com/webmasters/answer/9205520) needs sufficient real-user data; a small/new site may have none.

### Checks performed

- Packaging, HTML build and local validation pass, including from a fresh copy containing only tracked/unignored source files and no local addon/cache state.
- 8 HTML pages, 7 sitemap canonicals and 207 local references pass. Sitemap excludes 404 and source fragments.
- All 13 distinct external website links return HTTP 200. Old social image was separately confirmed HTTP 404; old GitHub links redirect to the renamed repository.
- Six deliberate generated-output regressions were rejected: wrong canonical, escaped base path, missing anchor, duplicate ID, malformed JSON-LD and incorrect sitemap coverage. Output was restored afterward.
- Browser checks at 320, 390, 768, 1024 and 1440px cover all eight pages: no horizontal overflow or JavaScript exceptions. Mobile menu open/Escape/docs navigation pass. Lazy screenshots load and decode when scrolled into view. Desktop/mobile screenshots were inspected.
- Lighthouse CI assertions pass across 9 runs on 3 pages. Local full reports are in `build/lighthouse-reports/`; CI preserves equivalent artifacts for 14 days.
- Godot 4.7.2: editor import/reopen, main scene smoke run and `@tool` loading pass with no engine/script errors.
- `test_duel.gd`: 42,179 checks, 0 failures; duel scene, decks and UI layout: 0 failures; match session: 273 checks, 0 failures; multiplayer: 300 checks, 0 failures. JSON-defined cards still load.
- `python3 scripts/test-gdsync.py --godot /usr/local/bin/godot`: match, surrender, disconnect and late-admission scenarios pass using the real SDK's local transport, including inert offline autoload checks. This is not cloud-relay verification.
- `git diff --check` passes.

The full W3C Nu HTML service redirected POST requests with HTTP 307 to its incident page; validator.nu also failed. W3C confirms its validators are suspended during an [infrastructure incident](https://status.w3.org/incidents/rldclvrkyfxb). Structural local HTML checks pass, but **a complete hosted Nu validation is still pending**. The workflow exposes this as an optional manual check, rather than making deployment depend on an unavailable service.

### Automation

PRs and relevant main pushes run deterministic checks plus Lighthouse CI. Weekly Monday 06:17 UTC runs also check external links. Manual dispatch can enable external checks and hosted Nu validation independently. Performance budgets: >=91 performance, 100 accessibility/SEO, >=95 best practices, LCP <=2.5 s, CLS <=0.1 and TBT <=200 ms. Reports stay in GitHub artifacts; no paid or public temporary Lighthouse service is used. Node 22.19+ and pinned Lighthouse CI 0.18.0 are check-only tools authorized by the owner.

The Pages build always checks the generated HTML, links, metadata and sitemap before upload. Lighthouse runs in the separate SEO workflow. Requiring that check through branch protection is an owner setting, not a setting changed by this PR.

## 6. Remaining issues and external presentation

1. Merge/deploy review remains with the owner. Recheck the real published sitemap, canonical URLs, social image and nested custom 404 after deployment; a local Python server does not emulate Pages custom 404 responses.
2. Add real Google/Bing verification tokens, submit the sitemap and establish a traffic/indexing baseline. No authenticated search-console data or verification codes were available.
3. Root robots configuration belongs in the separate user-site repository. Its current 404 is not a crawl block. No project-level file can replace it.
4. Retry hosted Nu validation when W3C restores service; test deployed URLs in Schema.org Validator and Google Rich Results Test. Do not invent a review to remove Google's app rich-result warning.
5. Recheck real mobile PageSpeed/CrUX after deployment and over subsequent 28-day periods. CDN behavior and visitors' devices/networks differ from the local lab.
6. Existing repository issue outside SEO scope: `/addons/` is ignored and `git ls-files addons` is empty, although the working directory includes GD-Sync. A fresh public checkout therefore does not include that locally supplied SDK. The unchanged game CI fails in its regression step; a local clean-checkout reproduction reaches `test_multiplayer.gd` and fails with 299 checks / 1 failure because `addons/GD-Sync/Scripts/KeyStore.gd` is missing. All preceding game runners pass after editor import/reopen. Website generation passes without the SDK. README and website copy now explain its availability requirement; actual provisioning/licensing remains an owner decision. No vendor files, credentials or game dependencies were changed for SEO.
7. An existing contributor release instruction points to absent `release/README.md`; `scripts/README.md` exists. The website maintenance guide no longer depends on the missing file. Restore that release documentation separately before a distribution release.

### GitHub

The homepage link and 17 topics are already relevant; retain them. Suggested About description, for owner review: **Open-source Godot 4.7+ TCG framework with a playable card battle system, deck builder, JSON cards and offline AI.** Keep existing topics such as `godot`, `godot4`, `gdscript`, `tcg`, `trading-card-game`, `deck-builder` and `card-game-framework`; additional repetitive tags are unnecessary. Set the GitHub social preview to the committed project image if desired. README now links directly to the new docs hub.

The local Git origin still uses the former repository name; GitHub redirects it. It was not necessary to change the user's local remote configuration. Public website links now use `blkdmr/OpenTCG` directly.

### itch.io

The [live listing](https://blkdmr.itch.io/opentcg) states Godot 4.7+ and MIT code, consistent with the project. Its body still says multiplayer must be implemented and has an unqualified no-third-party-plugin claim. Suggested replacement for owner review:

> Build a Godot trading card game with OpenTCG, an open-source framework with a playable duel, deck editor, JSON cards and three offline AI difficulties. Offline play needs no account or network. The repository includes friendly multiplayer through GD-Sync; cloud setup requires your own project keys and cross-network validation remains open.

Keep the code/asset/SDK licensing distinction visible. The displayed source download is approximately 165 kB, unlike the current local source archive; verify the uploaded archive's actual contents/version before refreshing the description or claiming feature parity. Update download contents only after the release process and SDK inclusion are settled. No listing, file or devlog was published or changed.

### Godot Asset Library

The indexed [OpenTCG listing 5690](https://godotengine.org/asset-library/asset/5690) identifies OpenTCG 1.0.0, Templates, Godot 4.7 and MIT. It already links the correct source and website. Its indexed description treats multiplayer as an extension, so align it with the qualified repository status when updating the listing. Direct retrieval returned HTTP 403 during this audit; these observations use the search-indexed listing, not an authenticated Asset Library editor.

Do not confuse it with upstream [Card Framework 3616](https://godotengine.org/asset-library/asset/3616), whose Godot 4.6 listing refers to the foundation rather than the complete OpenTCG project. The upstream version table in the source changelog is historical. No Asset Library metadata was changed.

## 7. Google Search Console and Bing setup

1. In [Google Search Console](https://search.google.com/search-console), add the **URL-prefix property** `https://blkdmr.github.io/OpenTCG/`. Use that exact case, HTTPS and trailing slash. You cannot publish your own DNS verification for GitHub's shared `github.io` domain.
2. Select **HTML tag** verification. Copy Google's real complete `google-site-verification` meta element. Paste it at the named verification comment in the head of `site/index.html`. Do not insert a placeholder token. The builder preserves the tag. Submit a PR, deploy after review, inspect the published source and select Verify. Keep the tag permanently.
3. Submit `https://blkdmr.github.io/OpenTCG/sitemap.xml` in Sitemaps. Expect 7 indexable URLs, not a guaranteed 7 indexed pages.
4. Use URL Inspection on the homepage and guide URLs. Check the live response, allowed indexing and selected canonical. Request indexing for the homepage/docs hub after deployment. Investigate exclusions before creating more pages.
5. Monitor Performance weekly: queries, pages, countries, devices, impressions, clicks, CTR and average position. Save monthly exports and compare comparable 28-day windows. Treat branded and non-branded discovery separately.
6. Monitor Page indexing and sitemap processing. Check Core Web Vitals when field data becomes available; use Lighthouse/PSI lab tests while it is absent. See [Google's verification instructions](https://support.google.com/webmasters/answer/9008080).
7. In [Bing Webmaster Tools](https://www.bing.com/webmasters), import the verified Google property where offered, or obtain the real `msvalidate.01` tag and insert it at the same head comment. Submit the same sitemap and inspect key URLs. No IndexNow key or unsupported instant-indexing promise is added.

No analytics/tracking script was introduced. GitHub Insights and itch.io's owner dashboard can provide platform-side traffic/download context; they do not prove which specific website call to action converted without additional instrumentation.

## 8. SEO strategy: next 30, 60 and 90 days

Timings start after the reviewed deployment; they are actions and evaluation criteria, not traffic promises.

| Period | Work | Evidence to collect |
| --- | --- | --- |
| Days 1-30 | Confirm deployment and all 7 canonicals; configure Search Console/Bing; submit sitemap; resolve crawl exclusions; review old profile links; agree on SDK/release status and approve aligned external copy | Indexed/eligible URLs, first query/page exports, Lighthouse artifacts, GitHub referral data and itch.io downloads |
| Days 31-60 | Use actual non-branded queries and issue questions to improve titles/intros; add one substantive tutorial only when it solves a demonstrated need, such as a tested new card mechanic; update existing guides as code changes; share useful tutorials in relevant communities only with owner approval and within community rules | CTR by query/page where impressions are sufficient, guide visits/referrals, recurring setup questions, download trend |
| Days 61-90 | Compare equivalent 28-day windows; prioritize guides bringing useful repository/download referrals; check stale platform/version claims; publish a verified release/changelog update when ready; evaluate another technical guide using real feedback | Changes in non-branded impressions/clicks, indexing exclusions, useful referrals/downloads and regression-free performance |

Keep canonical landing pages stable. Prefer tested walkthroughs, source-linked examples and genuine community contributions. Avoid mass-generated keyword pages, duplicate translations, paid links or unsolicited promotional campaigns. A growing project should earn references through useful code and accurate documentation.

## 9. Maintenance from a smartphone

1. Open Search Console in the phone browser weekly. Review the last 28 days, query/page changes, indexing exclusions and sitemap status. Use desktop view if a table is hidden. Check Bing on the same cadence.
2. Open the repository's **Actions > Check website SEO and performance**. Run the workflow manually to get Lighthouse results without installing tools on the phone. Enable external links when needed; enable Nu only after the validator service recovers. Inspect the failed step and download the report artifact through the browser if necessary.
3. For a text correction, use GitHub's mobile web editor on `site/content/<guide>.html` or `site/index.html`. Create a branch/PR and wait for checks. Change guide titles/descriptions in `scripts/build-site.py` when needed. Do not edit generated `build/` files or add a project-subpath robots file.
4. Open the published site in portrait and landscape. Test the menu, docs, download/source links and a guide. Share previews may remain cached after an image change; check the real image URL before assuming the metadata is broken.
5. Review the PR diff and Actions results before the owner merges. The normal Pages workflow publishes the generated sitemap automatically. Recheck its URL after deployment and use URL Inspection for significant content changes.
6. Monthly, save Search Console exports and compare GitHub/itch.io dashboard trends. Keep Godot version, licensing, feature scope and download contents aligned across platforms. External listing edits remain a separate owner-approved action.
7. Screenshot/font changes require regenerating their committed optimized copies using the commands in [site/README.md](site/README.md#refresh-optimized-assets); request that work through a PR when working only from a phone. Deployment itself needs no local image converter.

## Delivery status

Changes are committed on `seo/github-pages` and [pull request #1](https://github.com/blkdmr/OpenTCG/pull/1) is open for review. The [GitHub-hosted SEO check](https://github.com/blkdmr/OpenTCG/actions/runs/52088192066) passed, including the fresh Pages artifact, all Lighthouse budgets and report upload. The existing [game workflow](https://github.com/blkdmr/OpenTCG/actions/runs/52088192032) fails in its regression step; the clean-checkout SDK failure was reproduced and is documented above. Local game checks pass when the supplied SDK is present. No merge, production deployment, external listing edit or verification submission was performed.
