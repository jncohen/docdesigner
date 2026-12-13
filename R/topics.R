# Help pages for topics rather than functions.
#
# Most of docdesigner is used from a document's YAML header, not by calling
# functions, so the reference needs pages a function-by-function manual has
# no place for: the header fields, the styles, the tokens. The styles and
# tokens pages are GENERATED from the installed styles and the schema when
# devtools::document() runs (the @eval tags below), so they cannot drift from
# what ships. Re-run devtools::document() after changing a style or the
# schema.

#' docdesigner: designed PDFs from R Markdown
#'
#' docdesigner provides R Markdown output formats for typeset PDF documents.
#' Authors select a style through a single field in the YAML header, and the
#' package generates the corresponding LaTeX. It includes seventeen styles in
#' two collections, academic and public, and supports the creation and
#' distribution of custom styles.
#'
#' @section How it is used:
#' Most work happens in the document's YAML header, not in R code:
#'
#' \preformatted{
#' ---
#' title: "Document Title"
#' author: "Your Name"
#' output:
#'   docdesigner::pdf_document:
#'     style: sociology
#' ---
#' }
#'
#' Knit the document as usual. The functions in this package check the
#' installation, list styles and help build new ones.
#'
#' @section Topics:
#' \describe{
#'   \item{\link{docdesigner_yaml}}{Every header field and format option,
#'     and the body syntax the package adds (callouts, margin tags).}
#'   \item{\link{docdesigner_styles}}{The styles that ship, one section
#'     each.}
#'   \item{\link{docdesigner_tokens}}{The design tokens a style is written
#'     in.}
#' }
#'
#' @section The guide:
#' The vignettes are chapters of one guide. List them with
#' \code{vignette(package = "docdesigner")}.
#' \enumerate{
#'   \item \code{vignette("getting-started", package = "docdesigner")}:
#'     install the package and make a first PDF.
#'   \item \code{vignette("writing-documents", package = "docdesigner")}:
#'     header fields, tables, figures, notes, citations, callouts.
#'   \item \code{vignette("choosing-a-style", package = "docdesigner")}:
#'     what each style is for.
#'   \item \code{vignette("particular-documents", package = "docdesigner")}:
#'     theses, drafts for review, web pages.
#'   \item \code{vignette("creating-styles", package = "docdesigner")}:
#'     writing a style of your own.
#'   \item \code{vignette("troubleshooting", package = "docdesigner")}:
#'     installation, LaTeX, fonts and header errors.
#' }
#'
#' @section Functions:
#' \describe{
#'   \item{Output formats}{\code{\link{pdf_document}}, \code{\link{html}}.}
#'   \item{Starting and checking}{\code{\link{designer_use}},
#'     \code{\link{designer_check}}.}
#'   \item{Looking at styles}{\code{\link{designer_styles}},
#'     \code{\link{designer_style}}, \code{\link{designer_specimens}},
#'     \code{\link{designer_gallery}}.}
#'   \item{Style sets}{\code{\link{designer_sets}},
#'     \code{\link{designer_install_set}},
#'     \code{\link{designer_update_sets}}.}
#'   \item{Writing a style}{\code{\link{designer_new_style}},
#'     \code{\link{designer_validate_style}}, \code{\link{designer_tokens}},
#'     \code{\link{designer_ai_context}},
#'     \code{\link{designer_design_brief}},
#'     \code{\link{designer_import_html}}.}
#' }
#'
#' @keywords internal
"_PACKAGE"

#' Header fields, format options and body syntax
#'
#' What a docdesigner document can say about itself. \emph{Document fields}
#' sit at the left margin of the YAML header. \emph{Format options} sit under
#' \code{docdesigner::pdf_document:}. The last section lists the body syntax
#' the package adds to Markdown.
#'
#' @section A full header:
#' \preformatted{
#' ---
#' title: "Divorce and Net Worth"
#' subtitle: "Evidence from the 2022 Survey of Consumer Finances"
#' author:
#'   - name: "First Author"
#'     dept: "Department of Sociology"
#'     inst: "Queens College, CUNY"
#'     address: "65-30 Kissena Blvd, Queens, NY 11367"
#'     email: "first.author@example.edu"
#'     web: "example.edu/~first"
#'   - name: "Second Author"
#' date: "December 2026"
#' abstract: |
#'   One paragraph that states the question, the data and the finding.
#' keywords:
#'   - household finance
#'   - divorce
#' kicker: "Research Brief"
#' warning: "DRAFT IN PROGRESS: DO NOT CIRCULATE"
#' acknowledgements: |
#'   I thank the department's workshop for comments.
#' bibliography: references.bib
#' output:
#'   docdesigner::pdf_document:
#'     style: methods
#'     title_layout: page
#'     doublespace: true
#' ---
#' }
#'
#' Indentation matters. \code{docdesigner::pdf_document:} is indented two
#' spaces and its options four. Every line of a multi-line field such as
#' \code{abstract: |} is indented by the same two spaces. A knit that fails
#' with "Parser error" or "did not find expected key" almost always means a
#' line of the header is indented differently from its neighbors.
#'
#' @section Document fields:
#' \describe{
#'   \item{\code{title}}{The title.}
#'   \item{\code{subtitle}}{A second line under the title.}
#'   \item{\code{author}}{A name, or a list of people; see Authors.}
#'   \item{\code{date}}{Any text.}
#'   \item{\code{abstract}}{The abstract. Every style prints it.}
#'   \item{\code{keywords}}{A list, printed with the abstract in styles that
#'     show keywords.}
#'   \item{\code{kicker}}{The small label above the title. Replaces the
#'     style's own ("POLICY BRIEF" in \code{policy}), adds one to a style
#'     that has none, and \code{kicker: ""} removes it.}
#'   \item{\code{warning}}{A line set between two rules, such as "DRAFT IN
#'     PROGRESS: DO NOT CIRCULATE". \code{warning: auto} prints a "Review
#'     draft" line with the git version and date.}
#'   \item{\code{acknowledgements}}{A paragraph or more of thanks.
#'     \code{acknowledgments} also works.}
#'   \item{\code{bibliography}}{A \code{.bib} file of references.}
#'   \item{\code{csl}}{A citation style file. Without one, pandoc's default
#'     author-date style is used.}
#'   \item{\code{toc}}{\code{true} adds a table of contents.}
#' }
#'
#' @section Authors:
#' Each person in an \code{author} list may have:
#' \describe{
#'   \item{\code{name}}{Printed in the byline. Several authors are stacked.}
#'   \item{\code{dept}, \code{inst}}{Department and institution.}
#'   \item{\code{address}}{Postal address.}
#'   \item{\code{email}, \code{web}}{Printed as links.}
#'   \item{\code{corresponding}}{\code{true} marks the corresponding
#'     author.}
#'   \item{\code{orcid}}{Accepted, but not printed yet.}
#' }
#' One author gets a contact block (name, department and institution,
#' address, email, web): the one marked \code{corresponding: true}, or
#' otherwise the first with an \code{address}, \code{email} or \code{web}.
#' On a title page the contact block, the warning and the acknowledgements
#' stack at the foot of the page. In the header layout the warning sits
#' above the title, and the contact details and acknowledgements become an
#' unnumbered note at the foot of page 1.
#'
#' @section Thesis fields:
#' Used by the thesis title layout (styles \code{thesis} and
#' \code{qc-thesis}, or \code{title_layout: thesis}).
#' \describe{
#'   \item{\code{degree}}{The degree named on the title page.}
#'   \item{\code{institution}}{One line, or a list of lines.}
#'   \item{\code{committee}}{A list of people, each with a \code{name} and a
#'     \code{role}.}
#'   \item{\code{signatures}}{\code{true} prints a signature line for each
#'     committee member.}
#'   \item{\code{copyright}}{\code{true} adds a copyright page.}
#' }
#'
#' @section Format options:
#' Under \code{docdesigner::pdf_document:}. These are the arguments of
#' \code{\link{pdf_document}}.
#' \describe{
#'   \item{\code{style}}{A style name (see \link{docdesigner_styles}) or the
#'     path to a style folder. Default \code{minimal}.}
#'   \item{\code{title_layout}}{\code{header}: the title block at the top of
#'     page 1. \code{page}: title and abstract on a page of their own.
#'     \code{thesis}: a thesis title page and front matter. Without it, the
#'     style decides.}
#'   \item{\code{doublespace}}{\code{true} double-spaces the body text.
#'     Titles, headings, tables, captions, footnotes and code stay
#'     single-spaced.}
#'   \item{\code{markup}}{Turns draft markup on or off for one render, for
#'     example \code{markup: \{line_numbers: 0\}}. Keys:
#'     \code{line_numbers}, \code{paragraph_numbers}, \code{flags},
#'     \code{cite_keys}, \code{map}, \code{claim_check}, \code{changebars},
#'     \code{floats}.}
#'   \item{\code{version}}{The version printed in the page stamp of the
#'     \code{review} style. Default: the git short hash of the document.}
#'   \item{\code{changes_since}}{The version changebars compare against: a
#'     git tag, branch or commit, or the path to an earlier copy. Default:
#'     the latest git tag.}
#' }
#' Other options are passed to \code{\link[rmarkdown]{pdf_document}}. The
#' LaTeX engine is always \code{xelatex}, and section numbering comes from
#' the style.
#'
#' @section Body syntax:
#' \describe{
#'   \item{Callouts}{A fenced div with the class \code{callout} and an
#'     optional title is set as a boxed or ruled passage:
#'     \preformatted{
#' ::: \{.callout title="Key finding"\}
#' Body text.
#' :::
#'     }}
#'   \item{Margin tags}{In the \code{review} style, \code{[[TAG]]} prints in
#'     the margin beside its line, and \code{[[TAG: words]]} also prints the
#'     words in the text. Tags: \code{[[VERIFY]]} or \code{[[V]]},
#'     \code{[[CITE]]} or \code{[[C]]} (prints CITATION NEEDED),
#'     \code{[[FACT]]} or \code{[[F]]} (FACT CHECK), \code{[[RECOMPUTE]]} or
#'     \code{[[N]]}, \code{[[QUESTION]]} or \code{[[Q]]}, \code{[[TODO]]},
#'     \code{[[WEAK]]}, \code{[[CUT]]}, \code{[[CHECK]]}, \code{[[FIX]]}.
#'     Leave a space between a citation and a tag. In other styles tags
#'     print in the text as typed.}
#'   \item{Tables}{Short, simple tables are kept whole and may move to the
#'     top of the next page; long tables break across pages. In two-column
#'     styles every table is placed by LaTeX and is never split. Refer to
#'     tables by number.}
#'   \item{Figures}{A plot with a caption (chunk option \code{fig.cap}) is a
#'     numbered figure and may move. A plot without one stays where it is
#'     written.}
#' }
#'
#' @seealso \code{vignette("writing-documents", package = "docdesigner")}
#'   and \code{vignette("particular-documents", package = "docdesigner")}.
#' @name docdesigner_yaml
#' @aliases docdesigner_header docdesigner_tags
NULL

# ---- generated pages --------------------------------------------------------

# Text from a style or the schema -> Rd. Backslash, percent and braces are
# escaped, then `code` spans become \code{}.
dd_rd <- function(x) {
  x <- gsub("\\", "\\\\", x, fixed = TRUE)
  x <- gsub("%", "\\%", x, fixed = TRUE)
  x <- gsub("{", "\\{", x, fixed = TRUE)
  x <- gsub("}", "\\}", x, fixed = TRUE)
  gsub("`([^`]+)`", "\\\\code{\\1}", x)
}

dd_rd_item <- function(label, value) {
  paste0("#'   \\item{", label, "}{", value, "}")
}

# roxygen lines for ?docdesigner_styles: one section per installed style.
dd_doc_styles <- function() {
  st <- as.data.frame(designer_styles())
  out <- c(
    "@noMd",
    "@title The styles",
    "@description",
    paste0("The ", nrow(st), " styles that ship with docdesigner, by set. ",
           "Name one in a document's header:"),
    "\\preformatted{",
    "output:",
    "  docdesigner::pdf_document:",
    "    style: sociology",
    "}",
    paste0("This page is generated from the styles themselves. ",
           "\\code{\\link{designer_styles}()} lists what is installed on ",
           "this machine, including sets added with ",
           "\\code{\\link{designer_install_set}()}, and ",
           "\\code{\\link{designer_style}()} returns every token of one ",
           "style."),
    "@details",
    paste0("Styles modeled on publications borrow their layout and feel ",
           "with open typefaces. They are not those publications' own ",
           "templates."))
  for (i in seq_len(nrow(st))) {
    id <- st$style[i]
    s <- designer_style(id)
    m <- s$page$margins
    margins <- if (length(m)) {
      paste(paste0(names(m), " ", unlist(m), "in"), collapse = ", ")
    } else as.character(s$page$margin %||% "")
    cols <- s$page$columns %||% 1
    notes <- character()
    if (cols > 1) {
      notes <- c(notes, paste0("Two columns: every table is placed by LaTeX, ",
                               "wide tables span both columns, and no table ",
                               "splits across pages."))
    }
    if (identical(s$title$layout, "thesis")) {
      notes <- c(notes, paste0("Uses the thesis title layout: a title page, ",
                               "front matter numbered in roman, and chapters ",
                               "on new pages."))
    }
    if (isTRUE(s$markup$flags)) {
      notes <- c(notes, "Prints margin tags; see \\link{docdesigner_yaml}.")
    }
    out <- c(out,
      paste0("@section ", id, " (", st$set[i], " set):"),
      dd_rd(st$description[i]),
      "\\describe{",
      sub("^#' ", "", c(
        dd_rd_item("Typefaces", dd_rd(paste0(
          s$typography$body, " text",
          if (!identical(s$typography$heading, s$typography$body))
            paste0(", ", s$typography$heading, " headings"),
          ", ", s$typography$mono, " code"))),
        dd_rd_item("Type size", dd_rd(paste0(
          s$typography$base_size, ", line height ", s$typography$line_height))),
        dd_rd_item("Page", dd_rd(paste0(
          s$page$papersize, ", ", cols, if (cols == 1) " column" else " columns",
          if (nzchar(margins)) paste0("; margins ", margins)))),
        dd_rd_item("Sections", if (isTRUE(s$headings$number_sections))
          "numbered" else "unnumbered"),
        dd_rd_item("Title", paste0("\\code{", dd_rd(s$title$layout %||% "header"),
                                   "} layout by default")))),
      "}",
      notes)
  }
  c(out,
    paste0("@seealso \\code{vignette(\"choosing-a-style\", package = ",
           "\"docdesigner\")}; the gallery at ",
           "\\url{https://jncohen.github.io/docdesigner/articles/gallery.html}."),
    "@name docdesigner_styles",
    paste0("@aliases ", paste0("style_", gsub("-", "_", st$style), collapse = " ")))
}

# roxygen lines for ?docdesigner_tokens: every token in the schema, grouped
# by the first part of its key.
dd_doc_tokens <- function() {
  tk <- designer_tokens()
  tk <- tk[tk$status != "deprecated", , drop = FALSE]
  group <- sub("\\..*$", "", tk$key)
  titles <- c(id = "Identity", label = "Identity", description = "Identity",
              inherits = "Identity")
  group[group %in% names(titles)] <- "identity"
  out <- c(
    "@noMd",
    "@title Design tokens",
    "@description",
    paste0("The ", nrow(tk), " tokens a style's \\code{format.yml} can set. ",
           "A style declares only the tokens that differ from the defaults ",
           "below. This page is generated from the package's token schema; ",
           "\\code{\\link{designer_tokens}()} returns the same table as a ",
           "data frame."),
    "@details",
    paste0("A token is one line of \\code{format.yml}, written as a dotted ",
           "key and a value: \\code{typography.base_size: 10pt}. In a key, ",
           "\\code{<h>} stands for a heading level, \\code{h1} to ",
           "\\code{h4}. Check a style against the schema with ",
           "\\code{\\link{designer_validate_style}()}."))
  for (g in unique(group)) {
    rows <- tk[group == g, , drop = FALSE]
    out <- c(out,
      paste0("@section ", toupper(substr(g, 1, 1)), substr(g, 2, nchar(g)), ":"),
      "\\describe{",
      vapply(seq_len(nrow(rows)), function(i) {
        r <- rows[i, ]
        parts <- c(
          if (!is.na(r$allowed) && nzchar(r$allowed)) dd_rd(r$allowed) else dd_rd(r$type),
          if (!is.na(r$default) && nzchar(r$default))
            paste0("Default: \\code{", dd_rd(r$default), "}"),
          if (!is.na(r$doc) && nzchar(r$doc)) dd_rd(trimws(r$doc)))
        paste0("  \\item{\\code{", dd_rd(r$key), "}}{",
               paste(sub("\\.$", "", parts), collapse = ". "), ".}")
      }, character(1)),
      "}")
  }
  c(out,
    paste0("@seealso \\code{vignette(\"creating-styles\", package = ",
           "\"docdesigner\")}."),
    "@name docdesigner_tokens")
}

#' @eval dd_doc_styles()
NULL

#' @eval dd_doc_tokens()
NULL
