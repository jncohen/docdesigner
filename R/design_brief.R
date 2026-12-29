# The design constraint brief.
#
# Generated FROM inst/engine/schema.yml (the single source of truth for the
# token vocabulary; see R/schema.R's header) so it can never drift out of
# sync with what the engine actually accepts. Purpose: hand this document to
# whoever designs a new style, in whatever tool, so the design stays *within*
# what docdesigner can express, instead of producing something
# plausible-looking that designer_import_html() can only partially
# translate. This brief is step 1 of that pipeline; step 2 is
# designer_import_html() (R/import_html.R).

# Short, hand-written purpose text per color role. schema.yml declares the
# roles but not what each is *for* -- that's exactly the kind of thing a
# design brief needs and a machine-readable schema doesn't carry.
dd_role_doc <- function() {
  c(
    accent     = "Primary identifying color. Headings, the title, rules, and links unless overridden. Every style must set this.",
    accent2    = "Optional secondary accent. Nullable -- most shipped styles leave it unset. Use sparingly if at all; this is not a second primary color.",
    text       = "Body text color. Every style must set this.",
    muted      = "Secondary text: byline, date, captions, muted labels. Every style must set this.",
    rule       = "Color of hairlines and rules (under headings, under the title).",
    background = "Page background color. Nullable -- null means the paper's default (effectively white).",
    code_bg    = "Fill behind code blocks. Nullable -- null means no fill.",
    knockout   = "Color of text drawn on top of an accent-filled bar. Defaults to white-on-accent."
  )
}

#' The design constraint brief
#'
#' Generates a Markdown document that states docdesigner's token vocabulary
#' as hard design constraints: the color roles, the bundled fonts, the named
#' scale steps (space, rule weight, margin, width), the bounded type scale,
#' and the `title.layout` structures. Give this to whoever designs a new
#' style, before they start, so the result is something
#' [designer_import_html()] can actually translate rather than a design that
#' merely resembles one.
#'
#' This is generated from `inst/engine/schema.yml`, not hand-maintained, so
#' it cannot drift from what the engine actually accepts the way a
#' hand-written brief would as the schema evolves.
#'
#' @param path If given, write the brief to this file. Otherwise return it as
#'   a character vector of lines.
#' @return Character vector of Markdown lines, invisibly if `path` is given.
#' @examples
#' brief <- designer_design_brief()
#' head(brief, 12)
#' @export
designer_design_brief <- function(path = NULL) {
  schema <- dd_schema()
  scale_table <- function(name) {
    steps <- schema$scales[[name]]
    paste0("`", names(steps), "` = ", unlist(steps), collapse = ", ")
  }

  L <- c(
    "# docdesigner design brief",
    "",
    "This brief states what a print PDF style for **docdesigner**, an R Markdown",
    "rendering engine, can and cannot do. It is a reference for a design already",
    "agreed on, not a request to start one. If you are an AI assistant, first ask",
    "the person what the style is for, who reads it, what it should resemble and",
    "what is fixed, and get their approval of a design; `AI-INSTRUCTIONS.md`, if",
    "you have it, lists the questions.",
    "",
    "The engine only understands a fixed, bounded set of",
    "design tokens; it cannot render anything outside them. Treat every",
    "constraint below as a hard boundary, not a suggestion: a design that",
    "relies on something not listed here (a gradient, a fifth accent hue, an",
    "arbitrary font) will only be partially recoverable when it's imported",
    "back into docdesigner.",
    "",
    "This is a **print** design, not a responsive web page. Design for a",
    "single fixed page width (see `page.margin` below), not a fluid layout.",
    "",
    "## Color",
    "",
    "Exactly these roles exist. Do not introduce more distinct hues than",
    "this list allows.",
    ""
  )

  roles <- schema$roles
  docs <- dd_role_doc()
  for (r in roles) {
    L <- c(L, paste0("- **", r, "**: ", docs[[r]] %||% ""))
  }

  L <- c(L, "",
    "## Fonts",
    "",
    paste0("Bundled with docdesigner: ",
           paste0("*", schema$bundled_fonts, "*", collapse = ", "), "."),
    "",
    paste0("In every TeX installation, so also usable with no extra work: ",
           paste0("*", schema$tex_fonts, "*", collapse = ", "), "."),
    "",
    "*TeX Gyre Heros* (a Helvetica-like face) is the one sans-serif available",
    "without supplying files. Any other face means shipping its files with",
    "the style (`fonts.<Family>.regular/bold/italic/bolditalic`).",
    "",
    "Font roles: `typography.body`; `typography.heading` (falls back to",
    "body); `typography.mono` (code); and two optional roles,",
    "`typography.display` (titles and headings set in a display face) and",
    "`typography.label` (small sans furniture: kickers, callout titles, table",
    "headers). The roles allow up to five families; good designs use two or",
    "three.",
    "",
    "## Type scale",
    "",
    paste0("- Base body size: one of ", paste0("`", schema$tokens$typography.base_size$values, "`", collapse = ", "), "."),
    "- Line height: 1.0-2.0x (typical: 1.2-1.4).",
    "- Heading sizes are a *multiple of the base size*, not a free value: h1/h2/h3 each between 0.5x and 4.0x body size. A typical scale is h1 around 1.3-1.5x, h2 around 1.1-1.2x, h3 at or near 1.0x.",
    "- Heading weight: light, regular, or bold. Nothing in between.",
    "- Heading case: none, upper, lower, or smallcaps.",
    "",
    "## Rules and rhythm \u2014 named steps only",
    "",
    "These are enums, not free dimensions. A design that uses a rule weight",
    "or a spacing value off this list cannot be represented exactly.",
    "",
    paste0("- Rule weight: ", scale_table("rule_weight")),
    paste0("- Vertical space (heading/paragraph spacing): ", scale_table("space")),
    paste0("- Paragraph indent: ", scale_table("indent")),
    paste0("- Page margin: ", scale_table("margin"), " (or a custom margin in inches, 0.4-2.0)"),
    "",
    "## Line length and page proportions",
    "",
    "**Set the body to 60-72 characters per line** (spaces included) in a",
    "single-column design, and 40-55 per column in a two-column one. This is",
    "the most important constraint here: a long line is what makes a page",
    "read like a memo rather than a journal. Count characters on a full line",
    "of body text in the design before calling it done.",
    "",
    "- On US letter paper (8.5in wide) a serif body at 10-12pt sets roughly",
    "  14-17 characters per inch, so a single column wants a text block about",
    "  4.2-4.8in wide: side margins of roughly 1.85-2.0in. One-inch side",
    "  margins give 90-105 characters, which is too long.",
    "- If generous side margins look wrong for the design, raise the body",
    "  size by half a point or a point rather than widening the text block,",
    "  or use two columns.",
    "- Keep the bottom margin at least as large as the top. A tall, narrow",
    "  text block with thin top and bottom margins looks like a printout;",
    "  give the page some vertical air as well.",
    "- In a screen mockup the page is 816px wide (letter at 96px per inch),",
    "  so a single-column text block is about 400-460px wide.",
    "",
    "## Title treatment",
    "",
    "`title.layout` decides structure only: whether the title block opens",
    "the first body page or takes a page of its own. Design the title's",
    "look (alignment, case, rule, kicker, subtitle, abstract panel) with the",
    "other `title.*` tokens; they apply to every layout.",
    ""
  )

  ti <- schema$tokens$title.layout
  for (v in ti$values) {
    m <- regmatches(ti$doc, regexpr(paste0(v, ": [^.]*\\."), ti$doc))
    doc <- if (length(m) && nzchar(m)) sub(paste0("^", v, ": "), "", m) else ""
    L <- c(L, paste0("- **", v, "**", if (nzchar(doc)) paste0(" -- ", doc) else ""))
  }

  mk <- schema$tokens[grepl("^markup[.]", names(schema$tokens))]
  MARKUP_TOKENS <- vapply(names(mk), function(k) {
    paste0("- `", k, "`", if (!is.null(mk[[k]]$doc)) paste0(": ", mk[[k]]$doc) else "")
  }, "", USE.NAMES = FALSE)

  L <- c(L, "",
    "On a title page (`page`), the title block sits about a third of the way",
    "down (`title.page.offset`, a fraction of the text height), and the",
    "abstract sits either on the title page or at the head of the first body",
    "page (`title.page.abstract`). The title page carries no running head,",
    "band or folio.",
    "",
    "A model that shows both a standalone title page and a first page with",
    "the title at its head is two layouts of one style: design the tokens",
    "once and both render. The importer does not infer the layout; set it",
    "by hand.",
    "",
    "## Tables and code",
    "",
    paste0("- Table style: one of ", paste0("`", schema$tokens$table.style$values, "`", collapse = ", "), "."),
    paste0("- Code syntax theme: one of ", paste0("`", schema$tokens$code.highlight$values, "`", collapse = ", "), "."),
    "",
    "## Quotes, callouts and the abstract",
    "",
    "Three block elements set text apart. Make them distinguishable at a glance:",
    "if quotes carry a left bar, give the callout a fill or a border instead.",
    "",
    paste0("- Quote: indent ", scale_table("indent"), "; style `normal` or `italic`;",
           " any color role; optional left accent bar."),
    paste0("- Callout (the author's key point, with a short title): ",
           paste0("`", schema$tokens$callout.style$values, "`", collapse = ", "),
           "; a color role for the bar, border and title; a fill tint of 0-40% of that color;",
           " title case none, upper or smallcaps."),
    "- Abstract: label as a heading, run in, or none; optional rule below;",
    "  optional box with a background role.",
    "",
    "## Making the HTML importable",
    "",
    "`designer_import_html()` reads the page's CSS literally. Follow these",
    "conventions or the values will not be found:",
    "",
    "- Put all CSS in one `<style>` block in the page's `<head>`.",
    "- Style plain element selectors: `body`, `h1`, `h2`, `h3`. Classes and",
    "  descendant selectors are not read for these values.",
    "- Declare the palette as custom properties on `:root`: `--accent`,",
    "  `--color-text`, `--color-muted`, `--color-background`.",
    "- The accent is read from `h1 { color }` first and `--accent` only when",
    "  `h1` sets no color. If headings are not in the accent color, let `h1`",
    "  inherit its color from `body` and declare `--accent`.",
    "- Give `body` a `font-size` in px and a unitless `line-height`; give each",
    "  heading a `font-size` in px, a `font-weight` and, if used, `text-transform`.",
    "- Name fonts by family (`font-family: \"Source Serif 4\", serif`).",
    "",
    "The import never reads layout: title layout, margins, columns, running",
    "heads, rules and color roles are set by hand from the design. A",
    "stylesheet page listing every token value by name makes that step",
    "mechanical.",
    "",
    "## Markup styles: drafts to be marked up by hand",
    "",
    "Most styles dress a finished document for a reader. A *markup style*",
    "dresses a draft for its author: printed to be read slowly and written",
    "on, with every page leading back to a spot in the source. The shipped",
    "example is `review`; start any markup style from it. These tokens make",
    "a style a markup style. Each is off by default.",
    "",
    MARKUP_TOKENS,
    "",
    "A markup style follows different rules from a publication style:",
    "",
    "- **One column.** Numbers, tags and changebars live in the margins; the",
    "  validator warns on `markup.*` with `page.columns: 2`.",
    "- **A wide outer margin for handwriting.** Any `markup.*` token lifts the",
    "  1.25in margin cap: `page.margins.outer` may go to 3.5in (`review`",
    "  uses 3in). One-sided (`page.twoside: false`) keeps it on the right.",
    "- **Nothing floats.** `markup.floats: false` keeps a table or figure",
    "  beside the text that discusses it.",
    "- **Stable lines.** A short measure, open leading, ragged right and no",
    "  hyphenation keep line breaks, and so line numbers, stable between",
    "  printouts.",
    "- **The tags belong to the engine.** `[[V]]`, `[[C]]`, `[[TODO]]` and the",
    "  rest are fixed. A style switches them on (`markup.flags`) and colors",
    "  them (`markup.flag_color`); it cannot add or rename one.",
    "",
    "## Explicitly out of bounds",
    "",
    "- Gradients, drop shadows, or any effect implying a light source.",
    "- More than two accent hues (`accent` + optional `accent2`).",
    "- Background images or photography behind text.",
    "- Partial transparency on text or rules (must survive grayscale print).",
    "- More than four heading levels.",
    "- Arbitrary pixel font sizes not expressible as one of the base sizes",
    "  above, or a heading scale multiple of one.",
    "",
    "## What to do with the result",
    "",
    "**If you write `format.yml` directly**, start from the nearest shipped",
    "style, declare only the tokens that differ, comment each with the reason",
    "for its value, then validate and render:",
    "",
    "```r",
    "docdesigner::designer_new_style(\"your-style-id\", from = \"minimal\",",
    "                                path = \".\", complete = FALSE)",
    "docdesigner::designer_validate_style(\"your-style-id\")",
    "rmarkdown::render(\"paper.Rmd\",",
    "  output_format = docdesigner::pdf_document(style = \"your-style-id\"))",
    "```",
    "",
    "Fix every validation error first. Then look at the rendered pages: a",
    "valid style can still set a bad page, and only the page shows it.",
    "",
    "**If you designed in a visual tool**, export the design as **standalone",
    "HTML** (one self-contained page). Then, in R:",
    "",
    "```r",
    "docdesigner::designer_import_html(",
    "  html = \"path/to/export.html\",",
    "  id   = \"your-style-id\",",
    "  from = \"minimal\"",
    ")",
    "docdesigner::designer_validate_style(\"your-style-id\")",
    "```",
    "",
    "The import extracts color, font, and type-scale values mechanically.",
    "It does not set `title.layout` or any other structural token; those",
    "are still your call, informed by which archetype you designed toward",
    "above. `?docdesigner::designer_import_html` lists exactly",
    "what is and isn't extracted."
  )

  if (!is.null(path)) {
    writeLines(L, path)
    message("Wrote design brief to ", path)
    return(invisible(L))
  }
  L
}
