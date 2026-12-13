#' Start a docdesigner document
#'
#' Creates a small starter R Markdown file. Package defaults already know where
#' the bundled fonts and style sets live, so project-local copies are only
#' needed for users who want to edit those assets.
#'
#' @param path Destination directory, for example `"."` for the working directory.
#' @param template One of `"pdf"` or `"html"`.
#' @param file Optional output filename. Defaults to `<template>.Rmd`.
#' @param overwrite If `TRUE`, replace an existing starter file.
#' @param local_assets If `TRUE`, also copy the fonts and style sets
#'   into the destination directory for local editing.
#' @return Invisibly returns the starter path.
#' @examples
#' dir <- file.path(tempdir(), "my-paper")
#' designer_use(dir)
#' list.files(dir)
#' unlink(dir, recursive = TRUE)
#' @export
designer_use <- function(path,
                         template = c("pdf", "html"),
                         file = NULL,
                         overwrite = FALSE,
                         local_assets = FALSE) {
  template <- match.arg(template)
  path <- normalizePath(path, winslash = "/", mustWork = FALSE)
  dir.create(path, recursive = TRUE, showWarnings = FALSE)

  starter_src <- system.file("rmarkdown", "templates", template,
                             "skeleton", "skeleton.Rmd",
                             package = "docdesigner")
  if (!nzchar(starter_src)) {
    starter_src <- file.path("inst", "rmarkdown", "templates", template,
                             "skeleton", "skeleton.Rmd")
  }
  if (!file.exists(starter_src)) {
    stop("Could not find the docdesigner starter template: ", template,
         call. = FALSE)
  }

  file <- file %||% paste0(template, ".Rmd")
  starter_dst <- file.path(path, file)
  if (file.exists(starter_dst) && !isTRUE(overwrite)) {
    stop("Starter already exists: ", starter_dst,
         "\nUse overwrite = TRUE to replace it.", call. = FALSE)
  }
  file.copy(starter_src, starter_dst, overwrite = TRUE)

  message("Created: ", starter_dst)

  if (isTRUE(local_assets)) {
    copy_local_assets(path, overwrite = overwrite)
  }

  message("")
  message("Next step:")
  message("  Open ", starter_dst, " and knit it.")
  message("")
  message("Minimal output choices:")
  message("  docdesigner::pdf_document   # designed PDF")
  message("  docdesigner::html           # plain web HTML")
  message("")
  message("Styles are optional for PDFs. See docdesigner::designer_styles().")

  invisible(starter_dst)
}

#' Update local docdesigner assets
#'
#' Refreshes a project's own copies of the fonts and style sets, made with
#' `designer_use(local_assets = TRUE)`. Most projects use the files inside the
#' package and do not need it.
#'
#' @param path Destination directory, for example `"."` for the working directory.
#' @param source `"installed"` copies assets from the installed package;
#'   `"github"` downloads assets from the repository.
#' @param branch GitHub branch or tag to download when `source = "github"`.
#'   The default is the tag of the installed version, so the files match the
#'   package.
#' @param overwrite If `TRUE`, replace existing local files. The default keeps
#'   them, so that edits are not lost.
#' @return Invisibly returns `path`.
#' @examples
#' dir <- file.path(tempdir(), "local-assets")
#' designer_update_assets(dir)
#' list.files(dir)
#' unlink(dir, recursive = TRUE)
#' @export
designer_update_assets <- function(path,
                                   source = c("installed", "github"),
                                   branch = paste0("v", utils::packageVersion("docdesigner")),
                                   overwrite = FALSE) {
  source <- match.arg(source)
  path <- normalizePath(path, winslash = "/", mustWork = FALSE)
  dir.create(path, recursive = TRUE, showWarnings = FALSE)

  if (identical(source, "installed")) {
    copy_local_assets(path, overwrite = overwrite)
  } else {
    download_github_assets(path, branch = branch, overwrite = overwrite)
  }

  message("")
  message("Local docdesigner assets are in: ", path)
  message("")
  message("Most documents can keep short YAML and use bundled package assets.")

  invisible(path)
}

copy_local_assets <- function(path, overwrite = FALSE) {
  fonts_src <- dd_fonts_dir()
  sets_src <- dd_pkg_file("sets")

  copy_one <- function(src, dst) {
    if (!nzchar(src) || !file.exists(src)) {
      warning("Missing source asset: ", src, call. = FALSE)
      return(invisible(FALSE))
    }
    if (dir.exists(src)) {
      if (!isTRUE(overwrite) && length(list.files(dst))) {
        message("Skipped: ", dst, "  (use overwrite = TRUE to replace)")
        return(invisible(FALSE))
      }
      dir.create(dst, recursive = TRUE, showWarnings = FALSE)
      entries <- list.files(src, all.files = TRUE, no.. = TRUE,
                            full.names = TRUE)
      ok <- all(file.copy(entries, dst, overwrite = overwrite,
                          recursive = TRUE))
      if (isTRUE(ok)) {
        message("Copied:  ", dst)
      } else {
        warning("Could not copy all assets to: ", dst, call. = FALSE)
      }
      return(invisible(ok))
    }
    if (!file.exists(dst) || overwrite) {
      ok <- file.copy(src, dst, overwrite = overwrite, recursive = dir.exists(src))
      if (isTRUE(ok)) {
        message("Copied:  ", dst)
      } else {
        warning("Could not copy asset to: ", dst, call. = FALSE)
      }
    } else {
      message("Skipped: ", dst, "  (use overwrite = TRUE to replace)")
    }
  }

  copy_one(fonts_src, file.path(path, "fonts"))
  copy_one(sets_src, file.path(path, "sets"))

  invisible(path)
}

download_github_assets <- function(path, branch, overwrite = FALSE) {
  base <- paste0("https://raw.githubusercontent.com/jncohen/docdesigner/",
                 branch, "/")
  download_one <- function(remote, local) {
    if (file.exists(local) && !isTRUE(overwrite)) {
      message("Skipped: ", local, "  (use overwrite = TRUE to replace)")
      return(invisible(FALSE))
    }
    dir.create(dirname(local), recursive = TRUE, showWarnings = FALSE)
    url <- paste0(base, remote)
    message("Fetching: ", remote)
    utils::download.file(url, local, quiet = TRUE, mode = "wb")
    invisible(TRUE)
  }

  # Engine defaults are derived from schema.yml; there has been no
  # defaults.yml since the token engine landed, and requesting it 404'd and
  # aborted the whole refresh before any font or style was fetched.
  download_one("inst/engine/schema.yml",
               file.path(path, "engine", "schema.yml"))

  for (font in dd_asset_files("inst/fonts")) {
    download_one(file.path("inst/fonts", font), file.path(path, "fonts", font))
  }

  # Only the core sets live in the GitHub repo, and their paths follow FOLDER
  # names. A style's id and its set's id need not match those folders, so the
  # repo paths are rebuilt from the installed directories, not from the ids.
  idx <- suppressWarnings(dd_style_index())
  idx <- idx[idx$source == "core", , drop = FALSE]
  set_dirs <- unique(basename(dirname(dirname(idx$dir))))
  for (set in set_dirs) {
    download_one(file.path("inst/sets", set, "set.yml"),
                 file.path(path, "sets", set, "set.yml"))
  }
  for (d in idx$dir) {
    rel <- file.path("inst/sets", basename(dirname(dirname(d))), "styles",
                     basename(d), "format.yml")
    download_one(rel, file.path(path, sub("^inst/", "", rel)))
  }

  invisible(path)
}

dd_asset_files <- function(dir) {
  path <- file.path(getwd(), dir)
  if (dir.exists(path)) {
    return(basename(list.files(path, full.names = TRUE)))
  }

  installed <- system.file(sub("^inst/", "", dir), package = "docdesigner")
  if (dir.exists(installed)) {
    return(basename(list.files(installed, full.names = TRUE)))
  }

  character()
}
