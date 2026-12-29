# Build the printable documentation, for review on paper.
#
#   Rscript dev/print-manual.R [output directory]
#
# docdesigner-guide.Rmd is the guide: the six vignettes joined into one document and
# set in the `methods` style, single-spaced. Its R chunks are already run, so
# it knits on any machine with docdesigner, whatever version is installed.
# docdesigner-guide.pdf is that file rendered. Set GUIDE_STYLE to use another
# style (`review` has a wide writing margin and line numbers).
# docdesigner-reference.pdf is the reference manual R builds from the help
# pages (R CMD Rd2pdf).
#
# Needs the CURRENT source installed (R CMD INSTALL .), xelatex and pdflatex.

args <- commandArgs(trailingOnly = TRUE)
root <- normalizePath(".", winslash = "/")
stopifnot(file.exists(file.path(root, "DESCRIPTION")))
out_dir <- if (length(args)) args[[1]] else file.path(root, "dev", "out", "manual")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
out_dir <- normalizePath(out_dir, winslash = "/")
version <- read.dcf(file.path(root, "DESCRIPTION"))[, "Version"]

chapters <- c("getting-started", "writing-documents", "choosing-a-style",
              "particular-documents", "creating-styles", "troubleshooting")

work <- file.path(tempdir(), "dd-manual")
unlink(work, recursive = TRUE); dir.create(work)

# Push a chapter's headings down so its top level is ##, under the chapter
# title. Lines inside fenced code are left alone ("# comment" in R code is not
# a heading).
shift_headings <- function(x) {
  fence <- ""
  level <- integer(length(x))
  for (i in seq_along(x)) {
    mark <- regmatches(x[i], regexpr("^ {0,3}(`{3,}|~{3,})", x[i]))
    if (length(mark)) {
      mark <- trimws(mark)
      if (!nzchar(fence)) fence <- mark
      else if (startsWith(mark, fence) && grepl("^ *[`~]+ *$", x[i])) fence <- ""
    } else if (!nzchar(fence) && grepl("^#{1,6} ", x[i])) {
      level[i] <- nchar(sub(" .*$", "", x[i]))
    }
  }
  head <- level > 0
  if (any(head) && min(level[head]) < 2L) x[head] <- paste0("#", x[head])
  x
}

# Code the guide shows but does not run: `r ...` in text and a chunk inside a
# longer fence. Knitting the joined document must print them, not run them.
protect <- function(x) {
  x <- sub("^(`{3,}\\{r)", "`r ''`\\1", x)
  # The date line of the starter document's header, in Getting started.
  x <- sub("^date: \"`r ([^`]*)`\"$", "date: \"`r knitr::inline_expr(\"\\1\")`\"", x)
  gsub("`` `r ([^`]*)` ``", "`` `r knitr::inline_expr(\"\\1\")` ``", x)
}

# One chapter, knitted to Markdown: the YAML header dropped and its title made
# a level-one heading.
chapter_body <- function(name) {
  md <- file.path(work, paste0(name, ".md"))
  old <- options(knitr.table.format = "pipe"); on.exit(options(old))
  knitr::opts_knit$set(base.dir = work)
  knitr::knit(file.path(root, "vignettes", paste0(name, ".Rmd")), output = md,
              quiet = TRUE, envir = new.env())
  x <- readLines(md, encoding = "UTF-8", warn = FALSE)
  fence <- which(x == "---")
  title <- sub('^title: *"?(.*?)"?$', "\\1", grep("^title:", x[seq_len(fence[2])], value = TRUE))
  title <- sub("^[0-9]+\\. *", "", title)
  x <- protect(shift_headings(x[-seq_len(fence[2])]))
  # A link to another chapter's web page becomes a link within the document.
  x <- gsub(paste0("\\]\\((", paste(chapters, collapse = "|"), ")\\.html\\)"),
            "](#chapter-\\1)", x)
  c(paste0("# ", title, " {#chapter-", name, "}"), "", x, "")
}

guide <- c(
  "---",
  'title: "docdesigner: the guide"',
  paste0('subtitle: "For review, version ', version, '"'),
  'author: "Joseph N. Cohen"',
  paste0('date: "', format(Sys.Date(), "%B %d, %Y"), '"'),
  "toc: true",
  # Versions before 0.12.0 can give a table another table's column widths;
  # dd_preamble() has the same line and its reason.
  "header-includes:",
  "  - '\\AtBeginEnvironment{longtable}{\\ifx\\LTcaptype\\empty\\stepcounter{LT@tables}\\fi}'",
  "output:",
  "  docdesigner::pdf_document:",
  paste0("    style: ", Sys.getenv("GUIDE_STYLE", "methods")),
  "    doublespace: false",
  "---",
  "",
  unlist(lapply(chapters, chapter_body)))

guide_rmd <- file.path(out_dir, "docdesigner-guide.Rmd")
writeLines(enc2utf8(guide), guide_rmd, useBytes = TRUE)
message("Guide:     ", guide_rmd)
guide_pdf <- rmarkdown::render(guide_rmd, output_dir = out_dir,
                               intermediates_dir = work, quiet = TRUE,
                               envir = new.env())
message("           ", guide_pdf)

ref_pdf <- file.path(out_dir, "docdesigner-reference.pdf")
unlink(ref_pdf)
# Build first: the author list is written into DESCRIPTION only by R CMD build.
# --internals keeps the ?docdesigner overview, which also credits contributors.
owd <- setwd(work)
system2(file.path(R.home("bin"), "R"),
        c("CMD", "build", "--no-build-vignettes", shQuote(root)),
        stdout = FALSE, stderr = FALSE)
utils::untar(paste0("docdesigner_", version, ".tar.gz"))
setwd(owd)
status <- system2(file.path(R.home("bin"), "R"),
                  c("CMD", "Rd2pdf", "--no-preview", "--force", "--internals",
                    paste0("--output=", shQuote(ref_pdf)), shQuote(file.path(work, "docdesigner"))),
                  stdout = FALSE, stderr = FALSE)
if (!file.exists(ref_pdf)) stop("R CMD Rd2pdf failed (status ", status, ").")
message("Reference: ", ref_pdf)
