# OpenTCG website

A static English landing page presenting OpenTCG as an open-source card game framework for Godot, hosted on GitHub Pages. It uses the purple OpenTCG palette and loads the Inter and Pixelify Sans fonts from Google Fonts; a short inline script only toggles the mobile navigation menu. No npm packages or build dependencies are required. The source download and gameplay screenshots are copied into the site by the Python packaging script.

## Preview locally

From the repository root:

```sh
python3 scripts/package-itch.py
python3 -m http.server 8000 --directory site
```

Open `http://localhost:8000`. Check both wide and narrow layouts, open the screenshots, and download the ZIP.

## Publish on GitHub Pages

1. Push the prepared files to the `main` branch of `blkdmr/card-game-template`.
2. In the GitHub repository, open **Settings → Pages** and choose **GitHub Actions** as the source.
3. Run **Publish OpenTCG website** from the Actions tab, or push a change to `main`.
4. The build job creates the source download, copies screenshots, and uploads `site/`. A separate deploy job waits for the build to finish before publishing the artifact to Pages.
5. The expected address is `https://blkdmr.github.io/card-game-template/`.

The workflow requires the repository's Pages configuration and `github-pages` deployment environment to allow deployment. The site has been prepared locally; adding the workflow alone does not publish it until the changes are pushed and Pages is enabled.

If an older run reports `No artifacts named "github-pages"` immediately after a successful upload, push this workflow and start a new run. Separating the build and deploy jobs mitigates the [artifact-visibility race](https://github.com/actions/deploy-pages/issues/451). Re-running the old combined job can create duplicate artifacts in the same run.

All local URLs are relative, so images, styles, and downloads work beneath the repository subpath. If you fork or rename the repository, update the GitHub links and Open Graph image URL in `index.html`. Once an itch.io listing exists, its actual URL can be added to the page.

Official reference: [Using custom workflows with GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).
