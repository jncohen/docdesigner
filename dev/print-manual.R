# Build one printable PDF of the documentation, for review on paper.
#
#   Rscript dev/print-manual.R [output directory]
#
# Part 1 is the guide: the six vignettes joined into one document and set in
# the `review` style (wide writing margin, line and paragraph numbers).
# Part 2 is the reference manual R builds from the help pages (R CMD Rd2pdf).
# The two are joined with qpdf or pdfunite when either is installed.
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
  paste0('subtitle: "First draft for review, version ', version, '"'),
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
status <- system2(file.path(R.home("bin"), "R"),
                  c("CMD", "Rd2pdf", "--no-preview", "--force",
                    paste0("--output=", shQuote(ref_pdf)), shQuote(root)),
                  stdout = FALSE, stderr = FALSE)
if (!file.exists(ref_pdf)) stop("R CMD Rd2pdf failed (status ", status, ").")
message("Reference: ", ref_pdf)

both <- file.path(out_dir, paste0("docdesigner-manual-", version, ".pdf"))
unlink(both)
qpdf <- Sys.which("qpdf"); unite <- Sys.which("pdfunite")
if (nzchar(qpdf)) {
  system2(qpdf, c("--empty", "--pages", shQuote(guide_pdf), shQuote(ref_pdf), "--", shQuote(both)))
} else if (nzchar(unite)) {
  system2(unite, c(shQuote(guide_pdf), shQuote(ref_pdf), shQuote(both)))
} else if (requireNamespace("qpdf", quietly = TRUE)) {
  qpdf::pdf_combine(c(guide_pdf, ref_pdf), both)
}
if (file.exists(both)) message("Combined:  ", both) else
  message("No qpdf or pdfunite found: print the two PDFs separately.")
