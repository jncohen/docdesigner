# docdesigner

Knit attractive, publication-quality documents from R Markdown without deep LaTeX or design knowledge.

`docdesigner` is a **token-driven rendering engine** plus **distributable style sets**. A style is a small YAML file of design tokens; the engine turns those tokens into LaTeX. Styles are self-contained and independently upgradeable, and sets can be installed from GitHub.

> **Status: 0.11.0, alpha.** `R CMD check` passes on Linux and Windows, all
> seventeen styles render, and 108 checks that each style's tokens reach the page
> pass. See [Known limitations](#known-limitations). Testers can start with
> [alpha-testing-instructions.pdf](alpha-testing-instructions.pdf), or
> [TESTING.md](TESTING.md) for the short version.

See every style as a sample PDF in the
[style gallery](https://jncohen.github.io/docdesigner/articles/gallery.html).

## Install

```r
install.packages("remotes")   # skip if you already have it
remotes::install_github("jncohen/docdesigner", upgrade = "never")
```

PDF output needs Pandoc 3.1.8 or newer (RStudio includes it) and xelatex
(TinyTeX is enough).

No GitHub account or token is needed. If the install fails with
`HTTP error 401` / `Bad credentials`, an old GitHub token saved on your
computer is being sent and rejected. Remove it and install again:

```r
Sys.unsetenv("GITHUB_PAT")
gitcreds::gitcreds_delete()
```

If `GITHUB_PAT` is set in `.Renviron` (`usethis::edit_r_environ()`), delete
that line as well.

## Use

Name a style in the document's header and knit:

```yaml
---
title: "Document Title"
author: "Your Name"
output:
  docdesigner::pdf_document:
    style: policy
---
```

Change `style:` and the same document is typeset again in another design.
`designer_use()` writes a starter document, and RStudio offers the same
starter under **File > New File > R Markdown > From Template**.
`designer_styles()` lists the styles and `designer_check()` checks the
installation.

`docdesigner::html` writes plain body HTML for pasting into WordPress or
another content system.

## The guide

The documentation is a six-chapter guide. It is installed with the package
(`vignette(package = "docdesigner")`) and is on the
[website](https://jncohen.github.io/docdesigner/).

1. [Getting started](https://jncohen.github.io/docdesigner/articles/getting-started.html):
   install the package and make a first PDF.
2. [Writing a document](https://jncohen.github.io/docdesigner/articles/writing-documents.html):
   every header field, and how tables, figures, notes, citations and
   callouts are set.
3. [Choosing a style](https://jncohen.github.io/docdesigner/articles/choosing-a-style.html):
   the styles that ship and what each is for.
4. [Particular documents](https://jncohen.github.io/docdesigner/articles/particular-documents.html):
   theses, drafts for review with margin tags, and web pages.
5. [Creating a style](https://jncohen.github.io/docdesigner/articles/creating-styles.html):
   writing a style of your own, by hand or with an AI assistant.
6. [Troubleshooting](https://jncohen.github.io/docdesigner/articles/troubleshooting.html):
   installation, LaTeX, fonts and header errors.

In R, four help pages cover the same ground for reference: `?docdesigner`,
`?docdesigner_yaml` (header fields), `?docdesigner_styles` (each style) and
`?docdesigner_tokens` (the design tokens a style is written in).

## Known limitations

1. **Tables in two-column styles** (`nature`, `economist`) are floats: they
   move, never split across pages, and lose their column widths. See
   *Writing a document* in the guide.
2. **The author `orcid` is not printed.**
3. **`bulletin` uses TeX Gyre Heros**, which full TeX installations include.
   With TinyTeX, add it once: `tinytex::tlmgr_install("tex-gyre")`.
4. **The last page of a two-column document is not balanced**, so the right
   column can end well above the left.
5. **The bundled fonts take 3.4 MB.** That is too large for CRAN, which is on
   hold until they move.

## Repository layout

```text
R/
  engine.R                  token resolution, fonts, dd_preamble(), pdf_document()
  schema.R                  reads and validates the token schema
  sets.R                    install, list, update and scaffold styles and sets
  specimens.R               designer_specimens()
  html.R  html-assets.R     html() and its image and checklist helpers
  markup.R                  the review style's draft markup
  topics.R                  help pages for the header fields, styles and tokens
  gallery.R  check.R  use.R  styles.R  design_brief.R  import_html.R
  ai_context.R  utils.R
inst/engine/schema.yml      the token vocabulary and its defaults
inst/engine/*.lua           pandoc filters: authors, tables, table headers,
                            callouts, drop caps
inst/templates/docdesigner.tex   the LaTeX template pdf_document() renders through
inst/sets/                  the bundled style sets
inst/fonts/                 bundled fonts (3.4 MB)
inst/specimen/specimen.md   the document designer_specimens() renders
inst/rmarkdown/templates/   RStudio starter templates
design-sets/                style drafts; not part of the package
examples/                   example documents, including the gallery specimen
dev/                        development scripts (render, verify, specimens)
pkgdown/assets/specimens/   the gallery's PDFs and thumbnails
tests/test-package.R        tests run by R CMD check; they do not render PDFs
```

## Alpha testers

docdesigner is in alpha testing. Everyone who tries it and reports back is
credited here. To take part, follow the
[alpha testing instructions](alpha-testing-instructions.pdf) (or the short
version, [TESTING.md](TESTING.md)).

Thanks to:

- **Jacquelyn Apostolo** tested 0.11.0 on Windows with TinyTeX, including a
  35-page thesis converted from Word.
- **Fariha Hossain** tested 0.11.0 and diagnosed the "401 Bad credentials"
  install failure caused by a saved GitHub token.

Their reports led to the `pdf_document()` rename, the readable
`designer_styles()` listing and the install and template notes.
