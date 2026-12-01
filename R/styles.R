# Asset locator for designer_check(): the structural LaTeX template pdf_document()
# renders through. The token-driven engine lives in R/engine.R.
#
# `%||%` lives in R/utils.R.

dd_template <- function() dd_pkg_file("templates", "docdesigner.tex")
