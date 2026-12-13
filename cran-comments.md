## Submission

This is a new submission.

## Test environments

* Windows 11, R 4.5.1 (local)
* GitHub Actions: ubuntu-latest and windows-latest, R release

## R CMD check results

0 errors | 0 warnings | 1 note

* checking CRAN incoming feasibility: NOTE
  New submission.

## Notes for the reviewer

* The package renders PDFs with XeLaTeX. Examples, tests and vignettes do
  not need LaTeX: the example and tests that render a PDF run only in an
  interactive session where `xelatex` is found. Tests that need Pandoc are
  skipped when it is absent.
* Examples, tests and vignettes write only to `tempdir()`. No function has a
  default write location. `designer_install_set()` writes to
  `tools::R_user_dir("docdesigner", "data")` when the user calls it. Its
  example, and that of `designer_update_sets()`, are in `\dontrun{}` because
  both need git and a network connection.
* The package includes four font families under the SIL Open Font License
  1.1 and a LaTeX template derived from Pandoc's, under the BSD 3-clause
  license. Their copyright holders are listed in `inst/COPYRIGHTS`,
  which the `Copyright` field names; the license text for the fonts is in
  `inst/fonts/OFL.txt`.
