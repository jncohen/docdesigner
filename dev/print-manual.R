# Build the two printable PDFs of the documentation, for review on paper.
#
#   Rscript dev/print-manual.R [output directory]
#
# docdesigner-guide.pdf is the guide: the six vignettes joined into one document and set in
# the `review` style (wide writing margin, line and paragraph numbers).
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

# One chapter's body: the YAML header dropped, its title made a level-one
# heading, and every other heading pushed down a level. Lines inside fenced
# code are left alone ("# comment" in R code is not a heading).
chapter_body <- function(name) {
  x <- readLines(file.path(root, "vignettes", paste0(name, ".Rmd")),
                 encoding = "UTF-8", warn = FALSE)
  fence <- which(x == "---")
  title <- sub('^title: *"?(.*?)"?$', "\\1", grep("^title:", x[seq_len(fence[2])], value = TRUE))
  title <- sub("^[0-9]+\\. *", "", title)
  x <- x[-seq_len(fence[2])]
  in_code <- FALSE
  for (i in seq_along(x)) {
    if (grepl("^ {0,3}(```|~~~)", x[i])) { in_code <- !in_code; next }
    if (!in_code && grepl("^#+ ", x[i])) x[i] <- paste0("#", x[i])
  }
  # Chunk labels must be unique across the joined document.
  x <- sub("^```\\{r ([A-Za-z0-9_-]+)", paste0("```{r ", name, "-\\1"), x)
  c(paste("#", title), "", x, "")
}

guide <- c(
  "---",
  'title: "docdesigner: the guide"',
  paste0('subtitle: "For final review, version ', version, '"'),
  'author: "Joseph N. Cohen"',
  paste0('date: "', format(Sys.Date(), "%B %d, %Y"), '"'),
  "output:",
  "  docdesigner::pdf_document:",
  "    style: review",
  "    version: false",
  "    markup:",
  "      changebars: false",
  "      flags: false",
  "      claim_check: false",
  "---",
  "",
  unlist(lapply(chapters, chapter_body)))

work <- file.path(tempdir(), "dd-manual")
unlink(work, recursive = TRUE); dir.create(work)
guide_rmd <- file.path(work, "docdesigner-guide.Rmd")
writeLines(enc2utf8(guide), guide_rmd, useBytes = TRUE)
guide_pdf <- rmarkdown::render(guide_rmd, output_dir = out_dir, quiet = TRUE,
                               envir = new.env())
message("Guide:     ", guide_pdf)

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
