# Template website

A static English landing page for GitHub Pages. No JavaScript, npm packages, external fonts, or build dependencies are required. The source download and gameplay screenshots are copied into the site by the Python packaging script.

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
3. Run **Publish template website** from the Actions tab, or push a change to `main`.
4. The workflow builds the source download, copies screenshots, and publishes only `site/` using GitHub's Pages actions.
5. The expected address is `https://blkdmr.github.io/card-game-template/`.

The workflow requires the repository's Pages configuration and `github-pages` deployment environment to allow deployment. The site has been prepared locally; adding the workflow alone does not publish it until the changes are pushed and Pages is enabled.

All local URLs are relative, so images, styles, and downloads work beneath the repository subpath. If you fork or rename the repository, update the GitHub links and Open Graph image URL in `index.html`. Once an itch.io listing exists, its actual URL can be added to the page.

Official reference: [Using custom workflows with GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).
