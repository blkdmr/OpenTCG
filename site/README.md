# OpenTCG website

A static English, ASCII-only landing page presenting OpenTCG as an open-source card game framework for Godot, hosted on GitHub Pages. It shares the game's logo, pixel art, purple interface styling and locally hosted BoldPixels font. A short inline script toggles the mobile navigation menu. No npm packages or build dependencies are required. The Python packaging script copies screenshots, artwork, the font and its attribution into the site. All download links point to https://blkdmr.itch.io/opentcg.

## Preview locally

From the repository root:

```sh
python3 scripts/package-itch.py
python3 -m http.server 8000 --directory site
```

Open `http://localhost:8000`. Check both wide and narrow layouts, open the screenshots, and confirm the download buttons open the itch.io page.

Screenshots are maintained in `docs/screenshots/`. Keep them aligned with the current game before running the packaging script. Generated website assets are ignored by Git and recreated during the Pages build. The source archive stays in `release/` for distribution through itch.io.

## Publish on GitHub Pages

1. Push the prepared files to the `main` branch of `blkdmr/card-game-template`.
2. In the GitHub repository, open **Settings > Pages** and choose **GitHub Actions** as the source.
3. Run **Publish OpenTCG website** from the Actions tab, or push a change to `main`.
4. The build job packages the project, prepares the website assets, and uploads `site/`. The source archive is not copied into the site. A separate deploy job waits for the build to finish before publishing the artifact to Pages.
5. The expected address is `https://blkdmr.github.io/card-game-template/`.

The workflow requires the repository's Pages configuration and `github-pages` deployment environment to allow deployment. The site has been prepared locally; adding the workflow alone does not publish it until the changes are pushed and Pages is enabled.

If an older run reports `No artifacts named "github-pages"` immediately after a successful upload, push this workflow and start a new run. Separating the build and deploy jobs mitigates the [artifact-visibility race](https://github.com/actions/deploy-pages/issues/451). Re-running the old combined job can create duplicate artifacts in the same run.

All local URLs are relative, so images, styles and fonts work beneath the repository subpath. If you fork or rename the repository, update the GitHub links, itch.io URL and Open Graph image URL in `index.html`.

Official reference: [Using custom workflows with GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).
