# The documentation site

One static site: a landing page, a page per engine with all its examples, a visual
gallery and the DocC documentation of
every product. Its address is
`https://thorfuchs.github.io/Swift-Diagram-Engine/`. It publishes only **the newest
stable release**, built from that release's tag. Pull requests get a checked
preview, marked as such, which is never published.

| Path below `/Swift-Diagram-Engine/` | Content | Comes from |
| --- | --- | --- |
| `index.html`, `gallery/` | the pages | `Docs/Site` with values from the documented commit |
| `<Module>/documentation/…/` | DocC of each product and the command line | catalogues and symbol graphs of the documented commit |
| `gallery/drawings/`, `gallery/data/` | SVG, PDF and projected specifications | drawn by the documented commit |
| `gallery/manifest.json` | each drawing's input, engine version, theme, size and files | the build |
| `engines/` | every example of the gallery app, one page and one overview image per engine | drawn by the documented commit's `Apps/DiagramGallery` |
| `types/` | every diagram type with its data roles, options, presentation settings and engines, one page per model | the resources of `DiagramCatalog` in the documented commit; left out for a commit without `realizations.json` |
| `quickstart/`, `examples/` | output of the two programs; input files to download | `Examples/QuickStart`, fixtures |
| `build-info.json` | version, commits, routes, platform states, dependencies | the build |

## Preview it on your machine

A finished preview: open the pull request's *Documentation site* run, download
`docs-site-preview-<sha>`, then

```bash
unzip docs-site-preview-*.zip
mkdir site && tar -xzf docs-site-preview.tar.gz -C site
python3 Scripts/Docs/serve.py site        # http://localhost:8000/Swift-Diagram-Engine/
```

From a checkout, on a Mac with Xcode 27.2:

```bash
bash Scripts/Docs/site.sh --out /tmp/site
```

The renderers need macOS. To work on the pages on Linux, take the drawings from a
run's `docs-site-inputs-<sha>` artifact:

```bash
bash Scripts/Docs/site.sh --out /tmp/site --inputs /tmp/inputs
```

The scripts delete nothing: give each build a new directory. A local Linux build
without Apple symbol graphs lacks `DiagramViews`, and the links from `DiagramEngines` to its adapters are
not checked.

## How a drawing gets on the page

Nothing on the site is drawn by JavaScript in the browser or by hand.

1. `Scripts/Docs/inputs.py` builds the command line and three client packages
   against the documented commit and runs them. `Examples/SiteGallery` draws the
   entries of `Docs/Site/gallery.json`, `Examples/DatasetClient` draws one dataset on
   every engine, view and theme, `Examples/QuickStart` writes its own files, and the
   commands of `Docs/Site/site.json` run beside the files that readers download.
2. `Scripts/Docs/site.py` puts the results into the templates. A missing drawing
   stops the build.
3. `Scripts/Docs/check-site.py` checks the finished site.

To add a drawing, add an entry to `Docs/Site/gallery.json`: `id`, `file` (from the
documented checkout, or from the tooling with `"from": "tooling"`), `language`,
`title`, `alt`, `role` and, where needed, `theme`, `appearance` or `size`. The roles are
`source` (source beside the drawing; needs a `command` file name and a render command
in `site.json`), `theme`, `gallery` and `page` (placed by a template).

The capability table is not written by hand either. Platforms, outputs and
limits come from `DiagramRegistry.standardCapabilities`. *Drawn* appears only where
this build drew: macOS in the native inputs, Linux in a fresh probe. iOS and
visionOS are compiled by `ci.yml` and shown as *Linked*.

## Engine pages

`engines/<id>/` shows all examples of an engine. Nothing on it is maintained by hand:

1. On the Mac, `inputs.py` runs `swift run diagram-gallery-overview` in the documented
   commit's `Apps/DiagramGallery`. It writes one image per engine and fails if an example
   does not draw. The first run after a change to sources or examples draws all of
   them; later runs take the cached inputs.
2. `Scripts/Docs/sheets.py` reads the examples' manifests, cuts each image into its
   fields and writes a WebP picture per example. It needs Pillow
   (`python3-pil` on Ubuntu). An image that does not have the size its manifest asks
   for, or has an empty field, stops the build.
3. `site.py` fills `Docs/Site/engine.html` with the groups, titles and links to the sources.

New or changed examples appear without a change here. A new engine needs an entry under
`engines` in `Docs/Site/site.json`; the build fails until it has one. A change to
the layout in `Overview.swift` must be repeated in `sheets.py`; a test compares them.
The documented commit must contain the overview tool, so 0.4.1 and older cannot
be rebuilt with these pages.

## Runner split

Ubuntu resolves the release, probes the gallery on Linux, converts **all eight**
catalogues with strict warnings, checks the assembled site and handles Pages.
Xcode 27.2 is needed for the Apple renderers, PDFKit validation, SwiftUI examples
and public symbol graphs including DiagramViews. The Linux job relocates the
graphs to the documented checkout before DocC conversion so source links point
to that commit. Changes confined to site files skip the separate engine CI.

The Linux job alone resolves the dependencies. The Mac job builds with its
`Package.resolved`, so a renderer released while the Mac job waits for a runner
neither mixes versions nor stops the build.

Each cold build transfers the Apple inputs within the run. After site validation,
the workflow caches those inputs by schema, Xcode version, source and example
trees, drawing recipes, native scripts and resolved dependency revisions.
Changing only CSS or templates leaves that key intact. Releases also require
the exact release SHA and never consume preview caches. Preview writes are
scoped to the pull request. A manual rebuild on the default branch can seed
subsequent previews with validated release inputs. On a hit, the Mac job is
skipped. A missing entry requires one native build, and mismatched dependencies
or a stale release commit fail the build.

## Checks

The build fails when one of these fails:

- DocC with warnings as errors, for every catalogue.
- Every Swift example in the README and the articles compiles
  (`Scripts/CI/doc-examples.py`), on macOS including SwiftUI.
- Both quick-start programs and every shown command run, with the expected exit
  status. The duplicate-row example must fail and must not write a file.
- Every SVG is well-formed, runs no script and refers to nothing outside itself.
  Every PDF opens, has one page, the size of the SVG, and is not blank.
- In each chart of the shared dataset the bars have the heights and the order of
  the rows and stand side by side or stacked as the view says. The names and the
  unit are there.
- Every example of the gallery app is on its engine's page with its own picture.
- Every local link, anchor, image and DocC reference resolves below the path
  prefix. Every external link of the pages answers; links to files of the documented
  commit are looked up in its checkout. Every image has an
  alternative text and a size.
- Pages, DocC header and `build-info.json` state the same version and commit. A
  release's version equals its tag. No path of the build machine leaks.

`python3 Scripts/Docs/test_docs_site.py` tests the release decisions, the page parts and
the checks, including that each check notices a broken site.

Keyboard use, contrast, layout at 375 pixels and DocC's search are checked in a
browser by hand; there is no browser test in the workflow.

## When the workflow runs

| Event | Builds | Publishes |
| --- | --- | --- |
| Pull request to `main` that touches sources, docs, examples or these scripts | the head commit | no; keeps preview and inputs for 14 days |
| Release published: stable, not a draft or prerelease, highest version | the tag's commit | yes |
| *Release* workflow created a stable release | the newest stable release, through Run workflow | yes |
| Any other release | nothing, with a notice | no |
| Run workflow, from `main` | the newest stable release | yes; fails if there is none |
| Run workflow, from another ref | nothing; fails | no |

Every job runs on a fresh GitHub-hosted machine, so code from a pull request never
reaches a persistent one. Only the deploy job may write Pages, and it never runs
for a pull request. Production runs wait for each other. Just before
publishing, the deploy job asks again for the newest stable release and its
commit and refuses if either changed. Afterwards it reads the live site until it
serves the new commit and opens the main pages.

## Turning on GitHub Pages (once, by the owner)

1. Publish a stable release as `RELEASING.md` says. Its tag must contain
   `Docs/Site`, `Scripts/Docs` and the catalogues; 0.4.1 is the first that does.
2. **Settings → Pages → Source: GitHub Actions.**
3. **Settings → Environments → `github-pages` → Deployment branches and tags:**
   keep `main`. Add the tag rule `*.*.*` if you publish releases by hand; without it
   GitHub refuses the deploy job of such a run.
4. If the release came first: **Actions → Documentation site → Run workflow** on
   `main`.
5. Open the live site, compare version and commit with the release, reload a
   symbol page and search DocC. Then link the site from the README and the
   repository's website field.

## Recovery

- **The live site is wrong or gone:** run the workflow on `main`. It rebuilds the
  newest stable release.
- **A build fails:** the live site keeps its last good version. The message
  names the drawing, link or example.
- **A release did nothing:** read the notice of its run. Prereleases, drafts and older
  versions are skipped on purpose.
- **Deploy refused, "no longer the newest stable release" or "tag moved":** start
  the workflow again from `main`.
- **Roll back:** the site follows the newest stable release. Turn the newer
  release into a draft and run the workflow, or unpublish the site in the Pages
  settings.

## Origin

Layout, styles, scripts and workflow are adapted from the documentation site of
[Swift Math Engine](https://github.com/ThorFuchs/Swift-Math-Engine), Apache License 2.0.
Each adapted file says so. The pages load no third-party code, fonts or images.
