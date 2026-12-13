# docdesigner engine.
#
# Style files are flat: `dotted.key: value`, one per line, column zero. The
# engine expands them (R/schema.R) into the nested list this file consumes.
# Engine defaults are DERIVED FROM inst/engine/schema.yml -- there is no
# separate defaults file to drift out of sync.
#
# `%||%` and dd_hex() live in R/utils.R. Schema helpers live in R/schema.R.

DD_FORMAT_VERSION <- 2L

# ---- asset locations -------------------------------------------------------
dd_pkg_file <- function(...) {
  p <- system.file(..., package = "docdesigner")
  if (nzchar(p)) return(p)
  file.path(getwd(), "inst", ...)   # dev fallback (devtools::load_all)
}

# ---- font registry ---------------------------------------------------------
# Families bundled with the core package. A style may declare more under
# `fonts.<Family>.<face>` and ship the files in <style>/assets/fonts/ or
# <set>/assets/fonts/. This is what lets fonts travel with a set.
dd_builtin_fonts <- function() list(
  "Source Serif 4" = list(regular = "SourceSerif4-Regular.otf", bold = "SourceSerif4-Bold.otf",
                          italic = "SourceSerif4-It.otf", bolditalic = "SourceSerif4-BoldIt.otf"),
  "EB Garamond"    = list(regular = "EBGaramond-Regular.otf", bold = "EBGaramond-Bold.otf",
                          italic = "EBGaramond-Italic.otf", bolditalic = "EBGaramond-BoldItalic.otf"),
  "XITS"           = list(regular = "XITS-Regular.otf", bold = "XITS-Bold.otf",
                          italic = "XITS-Italic.otf", bolditalic = "XITS-BoldItalic.otf"),
  "Fira Code"      = list(regular = "FiraCode-Regular.ttf", bold = "FiraCode-Bold.ttf"),
  # LaTeX's own faces, the look of an unstyled R Markdown PDF. They ship with
  # every TeX distribution (fontspec's defaults), so they are not bundled:
  # `tex = TRUE` means "found by file name in the TeX tree", with no Path=.
  "Latin Modern"      = list(regular = "lmroman10-regular.otf", bold = "lmroman10-bold.otf",
                             italic = "lmroman10-italic.otf", bolditalic = "lmroman10-bolditalic.otf",
                             tex = TRUE),
  "Latin Modern Mono" = list(regular = "lmmono10-regular.otf", bold = "lmmonolt10-bold.otf",
                             tex = TRUE),
  # A Helvetica-like sans from the TeX Gyre collection, also in every TeX
  # distribution: a display and label face that needs no bundling.
  "TeX Gyre Heros"    = list(regular = "texgyreheros-regular.otf", bold = "texgyreheros-bold.otf",
                             italic = "texgyreheros-italic.otf", bolditalic = "texgyreheros-bolditalic.otf",
                             tex = TRUE)
)

dd_font_registry <- function(spec = NULL) {
  reg <- dd_builtin_fonts()
  for (fam in names(spec$fonts)) {
    reg[[fam]] <- dd_deep_merge(reg[[fam]] %||% list(), spec$fonts[[fam]])
  }
  reg
}

dd_font_dirs <- function(spec = NULL) {
  dir <- attr(spec, "dir")
  dirs <- character()
  if (!is.null(dir)) {
    dirs <- c(dirs,
              file.path(dir, "assets", "fonts"),
              file.path(dirname(dirname(dir)), "assets", "fonts"))
  }
  c(dirs, dd_pkg_file("fonts"))
}

# fontspec's Path= applies to a whole family, so all its faces must share a
# directory. Resolve on the regular face and require the rest beside it.
dd_font_family_dir <- function(family, reg, dirs) {
  files <- reg[[family]]
  if (is.null(files) || is.null(files$regular)) {
    stop("Unknown font family: ", family,
         "\nDeclare it as fonts.", family, ".regular, or use one of: ",
         paste(names(dd_builtin_fonts()), collapse = ", "), call. = FALSE)
  }
  # A TeX-tree family has no directory: xelatex finds it by file name.
  if (isTRUE(files$tex)) return("")
  hit <- dirs[file.exists(file.path(dirs, files$regular))]
  if (!length(hit)) {
    stop("Font file not found for family '", family, "': ", files$regular,
         "\nSearched: ", paste(dirs, collapse = ", "), call. = FALSE)
  }
  dir <- hit[[1]]
  missing <- vapply(files, function(f) !file.exists(file.path(dir, f)), logical(1))
  if (any(missing)) {
    stop("Font family '", family, "' is split across directories; ",
         "these faces are missing from ", dir, ": ",
         paste(unlist(files)[missing], collapse = ", "), call. = FALSE)
  }
  paste0(normalizePath(dir, winslash = "/", mustWork = FALSE), "/")
}

# ---- defaults, merging, inheritance ----------------------------------------
dd_deep_merge <- function(base, over) {
  if (is.null(over)) return(base)
  for (k in names(over)) {
    if (is.list(over[[k]]) && is.list(base[[k]])) base[[k]] <- dd_deep_merge(base[[k]], over[[k]])
    else base[[k]] <- over[[k]]
  }
  base
}

# Engine defaults are every token in schema.yml that declares one.
dd_defaults <- function() {
  tokens <- dd_token_table()
  flat <- list()
  for (k in names(tokens)) {
    d <- tokens[[k]]$default
    if (!is.null(d)) flat[[k]] <- d
  }
  dd_expand_dotted(flat)
}

dd_read_style <- function(dir) dd_expand_dotted(yaml::read_yaml(file.path(dir, "format.yml")))

dd_owning_set <- function(dir) {
  set_dir <- dirname(dirname(dir))
  man <- file.path(set_dir, "set.yml")
  if (file.exists(man)) yaml::read_yaml(man)$id %||% basename(set_dir) else basename(set_dir)
}

dd_inherit_chain <- function(dir) {
  chain <- list(); seen <- character()
  repeat {
    y <- dd_read_style(dir)
    id <- y$id %||% basename(dir)
    if (id %in% seen) {
      stop("Circular `inherits` in style '", id, "': ",
           paste(c(seen, id), collapse = " -> "), call. = FALSE)
    }
    seen <- c(seen, id)
    chain[[length(chain) + 1]] <- y
    parent <- y$inherits
    if (is.null(parent)) break
    pdir <- dd_style_dir(parent, prefer_set = dd_owning_set(dir))
    if (is.null(pdir)) {
      stop("Style '", id, "' inherits from '", parent, "', which is not installed.",
           call. = FALSE)
    }
    dir <- pdir
  }
  rev(chain)   # root first
}

dd_resolve_style <- function(style) {
  dir <- dd_style_dir(style)
  if (is.null(dir)) {
    stop("Unknown docdesigner style: ", style,
         "\nAvailable: ", paste(designer_styles()$style, collapse = ", "), call. = FALSE)
  }
  spec <- dd_defaults()
  for (layer in dd_inherit_chain(dir)) spec <- dd_deep_merge(spec, layer)
  spec$inherits <- NULL   # a resolution instruction, not a token
  attr(spec, "dir") <- dir
  spec
}

# ---- style discovery -------------------------------------------------------
dd_set_roots <- function() {
  # Later roots shadow earlier ones on an id collision, so a user set can
  # deliberately override a core style of the same name.
  c(core = dd_pkg_file("sets"),
    user = file.path(tools::R_user_dir("docdesigner", "data"), "sets"))
}

dd_style_index <- function() {
  rows <- list()
  roots <- dd_set_roots()
  for (src in names(roots)) {
    root <- roots[[src]]
    if (!dir.exists(root)) next
    for (set in list.dirs(root, recursive = FALSE)) {
      sdir <- file.path(set, "styles")
      if (!dir.exists(sdir)) next
      man <- file.path(set, "set.yml")
      set_id <- basename(set)
      if (file.exists(man)) {
        sy <- yaml::read_yaml(man)
        set_id <- sy$id %||% set_id
        fv <- suppressWarnings(as.integer(sy$format_version %||% 1L))
        if (is.na(fv) || fv > DD_FORMAT_VERSION) {
          warning("Skipping set '", set_id, "': it declares format_version ",
                  sy$format_version, " but this engine supports ", DD_FORMAT_VERSION,
                  ". Upgrade docdesigner.", call. = FALSE)
          next
        }
      }
      for (d in list.dirs(sdir, recursive = FALSE)) {
        f <- file.path(d, "format.yml")
        if (!file.exists(f)) next
        y <- yaml::read_yaml(f)
        rows[[length(rows) + 1]] <- data.frame(
          style = y$id %||% basename(d),
          label = y$label %||% basename(d),
          description = trimws(y$description %||% ""),
          set = set_id, source = src, dir = d,
          stringsAsFactors = FALSE)
      }
    }
  }
  if (!length(rows)) {
    return(data.frame(style = character(), label = character(), description = character(),
                      set = character(), source = character(), dir = character(),
                      stringsAsFactors = FALSE))
  }
  idx <- do.call(rbind, rows)
  for (id in unique(idx$style[duplicated(idx$style)])) {
    hits <- idx[idx$style == id, , drop = FALSE]
    winner <- hits[nrow(hits), ]
    warning("Style id '", id, "' is defined by more than one set (",
            paste(hits$set, collapse = ", "), "). Using the one from '",
            winner$set, "' (", winner$source, "). Rename one to disambiguate.",
            call. = FALSE)
  }
  idx
}

dd_style_dir <- function(style, prefer_set = NULL) {
  if (length(style) == 1L && dir.exists(style) &&
      file.exists(file.path(style, "format.yml"))) {
    return(style)
  }
  idx <- suppressWarnings(dd_style_index())
  hits <- idx[idx$style == style, , drop = FALSE]
  if (!nrow(hits)) return(NULL)
  if (!is.null(prefer_set) && any(hits$set == prefer_set)) {
    hits <- hits[hits$set == prefer_set, , drop = FALSE]
  }
  hits$dir[nrow(hits)]
}

#' List available docdesigner styles
#'
#' Prints each style under its set, with its description wrapped to the
#' console width. The value is an ordinary data frame (columns `style`,
#' `label`, `description`, `set`); `as.data.frame()` drops the printing.
#'
#' @return A data frame of styles with the set they come from, classed
#'   `dd_styles` for printing.
#' @examples
#' designer_styles()
#'
#' # The same information as an ordinary data frame
#' head(as.data.frame(designer_styles())[, c("style", "set")])
#' @export
designer_styles <- function() {
  idx <- dd_style_index()
  if (!nrow(idx)) return(data.frame())
  out <- idx[!duplicated(idx$style, fromLast = TRUE),
             c("style", "label", "description", "set"), drop = FALSE]
  rownames(out) <- NULL
  class(out) <- c("dd_styles", class(out))
  out
}

#' @export
print.dd_styles <- function(x, ...) {
  x <- as.data.frame(x)
  if (!nrow(x) || !all(c("style", "label", "description", "set") %in% names(x))) {
    print(x, ...)
    return(invisible(x))
  }
  width <- max(40L, getOption("width", 80L) - 2L)
  pad <- max(nchar(x$style)) + 4L
  for (set in unique(x$set)) {
    cat(set, "\n", sep = "")
    for (i in which(x$set == set)) {
      cat("  ", formatC(x$style[i], width = -(pad - 2L)), x$label[i], "\n", sep = "")
      desc <- strwrap(x$description[i], width = width - pad)
      if (length(desc)) cat(paste0(strrep(" ", pad), desc, "\n"), sep = "")
    }
    cat("\n")
  }
  invisible(x)
}

#' @export
as.data.frame.dd_styles <- function(x, ...) {
  class(x) <- setdiff(class(x), "dd_styles")
  x
}

#' Inspect one style's resolved tokens
#'
#' Every token a style renders with. Where the style does not set a token
#' itself, the value comes from the style it inherits from, and failing that
#' from the default.
#'
#' @param style Style name or path to a style directory.
#' @return A nested list of the style's tokens, with schema defaults and
#'   inherited values filled in.
#' @examples
#' spec <- designer_style("modern")
#' spec$typography$body
#' spec$color$accent
#' @export
designer_style <- function(style = "minimal") dd_resolve_style(style)

# ---- preamble generation ---------------------------------------------------
dd_pt <- function(x) as.numeric(sub("pt", "", x))

# Set a size with ABSOLUTE leading. \linespread (typography.line_height) scales
# every \selectfont, so a bare \fontsize{s}{l} inherits the body's stretch: a
# 1.62 body turned a title's 1.18 leading into ~1.9 and split a two-line title
# with a near-blank line. Display and furniture text -- title, subtitle,
# kicker, headings, abstract, captions, tables, footnotes -- states its own
# leading, so it resets the stretch first. Only body text keeps \linespread.
dd_size <- function(size, lead) {
  paste0("\\linespread{1}\\fontsize{", size, "}{", lead, "}\\selectfont")
}

dd_fontspec <- function(cmd, family, reg, dirs) {
  files <- reg[[family]]
  fontpath <- dd_font_family_dir(family, reg, dirs)
  # Ligatures=TeX: pandoc writes quotes as `` '' and dashes as -- ---. The main
  # font gets it from pandoc's template; a \newfontfamily face needs it here,
  # or a quoted heading prints its backticks.
  tail <- paste0("[", if (nzchar(fontpath)) paste0("Path=", fontpath, ","),
                 if (grepl("newfontfamily", cmd, fixed = TRUE)) "Ligatures=TeX,",
                 "BoldFont=", files$bold)
  if (!is.null(files$italic)) tail <- paste0(tail, ",ItalicFont=", files$italic,
                                             ",BoldItalicFont=", files$bolditalic)
  paste0(cmd, "{", files$regular, "}", tail, "]")
}

# A rule spec -> LaTeX, or "" when absent. `after` is the titlesec after-code.
dd_rule_tex <- function(r, default_weight, cmd = "\\titlerule") {
  if (is.null(r) || identical(r$position %||% "none", "none")) return("")
  w <- dd_len("rule_weight", r$weight, default_weight)
  paste0("{\\color{", r$color %||% "rule", "}", cmd, "[", w, "]}")
}

dd_preamble <- function(s) {
  ty <- s$typography; col <- s$color; hd <- s$headings; ti <- s$title
  reg <- dd_font_registry(s); dirs <- dd_font_dirs(s)
  base <- dd_pt(ty$base_size); L <- c()
  add <- function(...) L[[length(L) + 1]] <<- paste0(...)

  # rmarkdown's pdf_document appends its own `geometry:margin=1in` AFTER our
  # pandoc -V args. geometry lets later options win and `margin` sets all four
  # sides at once, so that default silently clobbered every per-side value,
  # and page.margin too, which is why every style rendered at 1in regardless of
  # its tokens. This preamble is injected via header-includes, i.e. after
  # \usepackage{geometry}, so \geometry{} here is the last word. The -V args in
  # dd_geometry() are kept so the package is still loaded with our values even
  # if rmarkdown ever stops supplying its default.
  add("\\geometry{", paste(dd_geometry_opts(s), collapse = ","), "}")

  add("\\usepackage{fontspec}"); add("\\usepackage{anyfontsize}")
  add(dd_fontspec("\\setmainfont", ty$body, reg, dirs))
  mono <- reg[[ty$mono]]
  mono_dir <- dd_font_family_dir(ty$mono, reg, dirs)
  add("\\setmonofont{", mono$regular, "}[", if (nzchar(mono_dir)) paste0("Path=", mono_dir, ","),
      "BoldFont=", mono$bold, ",Scale=", ty$mono_scale, "]")
  head_cmd <- ""
  if (!identical(ty$heading, ty$body)) {
    add(dd_fontspec("\\newfontfamily\\ddheadfont", ty$heading, reg, dirs))
    head_cmd <- "\\ddheadfont"
  }
  # Display face for titles and headings that ask for family: display. Unset,
  # it is the heading face.
  if (!is.null(ty$display) && !identical(ty$display, ty$heading)) {
    add(dd_fontspec("\\newfontfamily\\dddisplayfont", ty$display, reg, dirs))
  } else {
    add("\\newcommand{\\dddisplayfont}{", head_cmd, "}")
  }
  family_cmd <- function(f) switch(f %||% "heading",
    body = "\\rmfamily", display = "\\dddisplayfont", mono = "\\ttfamily", head_cmd)
  # Label/furniture face (kickers, callout titles, table headers). Loaded by
  # NAME so a style can point at a system grotesque (Arial, Archivo, ...)
  # without bundling it. \IfFontExistsTF guards a missing font, so \ddlabelfont
  # is always defined and safe to use; it degrades to the body face. A family
  # the registry knows (TeX Gyre Heros, a bundled face) is loaded by its files.
  if (!is.null(ty$label) && !is.null(reg[[ty$label]])) {
    add(dd_fontspec("\\newfontfamily\\ddlabelfont", ty$label, reg, dirs))
  } else if (!is.null(ty$label)) {
    add("\\IfFontExistsTF{", ty$label, "}{\\newfontfamily\\ddlabelfont{", ty$label,
        "}[Ligatures=TeX]}{\\providecommand{\\ddlabelfont}{}}")
  } else {
    add("\\providecommand{\\ddlabelfont}{}")
  }

  # colortbl (pulled in by xcolor's [table] option) can disturb booktabs
  # rule spacing, so it is loaded only for a style that actually shades rows.
  tstyle <- s$table$style %||% "booktabs"
  add(if (!is.null(s$table$zebra_color) || tstyle %in% c("grid", "zebra")) "\\usepackage[table]{xcolor}"
      else "\\usepackage{xcolor}")
  for (role in dd_schema()$roles) {
    if (!is.null(col[[role]])) add("\\definecolor{", role, "}{HTML}{", dd_hex(col[[role]]), "}")
  }
  add("\\color{text}")

  add("\\usepackage[explicit]{titlesec}")
  case_cmd <- function(case) switch(case %||% "none",
    upper = "\\MakeUppercase{#1}",
    lower = "\\MakeLowercase{#1}",
    # Small-caps headings are letterspaced, as small caps should be; set
    # tight they read smaller and weaker than the text they head.
    smallcaps = "{\\addfontfeature{LetterSpace=8}\\textsc{\\MakeLowercase{#1}}}",
    "#1")
  align_cmd <- function(align) switch(align %||% "left",
    center = "\\centering ", right = "\\raggedleft ", "")
  # [block] puts the heading on its own line (h1-h3); [runin] keeps it flush
  # with the paragraph that follows (h4) and never carries a numeric label,
  # regardless of headings.number_sections.
  hspec <- function(level, cmd, shape = "block") {
    h <- hd[[level]]
    size <- round(base * as.numeric(h$scale), 1); lead <- round(size * 1.2, 1)
    wt <- if ((h$weight %||% "bold") == "bold") "\\bfseries" else "\\mdseries"
    it <- if (identical(h$style, "italic")) "\\itshape" else ""
    txt <- case_cmd(h$case)
    # Each level takes its own counter (\thesection, \thesubsection, ...), so
    # number_sections numbers h1-h3 rather than h1 alone. [runin] (h4) is never
    # numbered: pandoc's --number-sections raises secnumdepth past h4, and a
    # cascading "1.1.1.1" in front of a run-in heading is never wanted.
    label <- if (isTRUE(hd$number_sections) && !identical(shape, "runin")) {
      paste0("\\the", sub("^\\\\", "", cmd), "\\hspace{0.6em}")
    } else ""
    fam <- family_cmd(h$family)
    # headings.<h>.bar.fill: the heading is set inside a filled bar across the
    # measure. titlesec typesets the label and the title separately, so the
    # number cannot sit inside a box drawn around the title alone. Instead the
    # label argument only STORES the number (\ddhlabel), and the title argument
    # draws the bar with the stored number inside. An unnumbered heading never
    # runs the label code, so its bar carries no number; the store is cleared
    # after each use.
    if (!is.null(h$bar$fill) && identical(shape, "block")) {
      fmt <- paste0(align_cmd(h$align), fam, dd_size(size, lead), wt, it)
      body <- paste0("\\colorbox{", h$bar$fill, "}{\\parbox{\\dimexpr\\linewidth-2\\fboxsep\\relax}{",
                     "\\strut\\color{", h$bar$text %||% "knockout", "}\\ddhlabel ", txt,
                     "\\strut}}\\gdef\\ddhlabel{}")
      return(paste0("\\titleformat{", cmd, "}[block]{", fmt, "}{\\gdef\\ddhlabel{", label,
                    "}}{0pt}{", body, "}"))
    }
    fmt <- paste0(align_cmd(h$align), fam, dd_size(size, lead), wt, it,
                  "\\color{", h$color %||% "accent", "}")
    # headings.<h>.rule: above sets the rule over the heading (in titlesec's
    # format argument, before the label), below under it (the after-code).
    rule <- dd_rule_tex(h$rule, "medium")
    if (nzchar(rule) && identical(h$rule$position, "above") && identical(shape, "block")) {
      fmt <- paste0(rule, "\\vspace{3pt}", fmt)
      rule <- ""
    }
    line <- paste0("\\titleformat{", cmd, "}[", shape, "]{", fmt, "}{", label, "}{0pt}{", txt, "}")
    if (nzchar(rule)) line <- paste0(line, "[\\vspace{2pt}", rule, "]")
    line
  }
  # headings.run_in names the levels that run into the following paragraph
  # instead of standing on their own line -- the ASA/Chicago sub-subheading
  # convention six of the shipped styles ask for. h4 is run-in unconditionally,
  # as it always was. Note that a run-in level loses its section number: the
  # label logic in hspec() keys off the shape, and a cascading "1.1.1" sitting
  # in front of a run-in heading is never what a journal wants.
  run_in <- as.character(hd$run_in %||% character())
  shape_of <- function(lvl) if (lvl %in% run_in) "runin" else "block"
  add("\\gdef\\ddhlabel{}")
  # headings.numbering: how the h1 number is written (1, I or A). Lower levels
  # build on it ("A.1").
  num <- hd$numbering %||% "arabic"
  if (!identical(num, "arabic")) {
    add("\\renewcommand{\\thesection}{\\", c(roman = "Roman", alpha = "Alph")[[num]], "{section}}")
  }
  # headings.<h>.new_page: every heading of that level opens a page -- thesis
  # chapters. titlesec's \<name>break hooks run before the heading.
  # Every other heading keeps a few lines below it on its page: \needspace
  # moves the heading over when it would otherwise sit alone at the foot,
  # parted from the text or list it introduces.
  add("\\usepackage{needspace}")
  for (lvl in c("h1", "h2", "h3")) {
    name <- c(h1 = "section", h2 = "subsection", h3 = "subsubsection")[[lvl]]
    if (isTRUE(hd[[lvl]]$new_page)) {
      add("\\newcommand{\\", name, "break}{\\clearpage}")
    } else {
      add("\\newcommand{\\", name, "break}{\\addpenalty{-300}\\needspace{",
          if (lvl == "h1") 4 else 3, "\\baselineskip}}")
    }
  }
  add(hspec("h1", "\\section"))
  add(hspec("h2", "\\subsection",    shape = shape_of("h2")))
  add(hspec("h3", "\\subsubsection", shape = shape_of("h3")))
  add(hspec("h4", "\\paragraph",     shape = "runin"))
  for (lvl in c("h1", "h2", "h3", "h4")) {
    cmd <- c(h1 = "\\section", h2 = "\\subsection", h3 = "\\subsubsection", h4 = "\\paragraph")[[lvl]]
    # titlesec: the STARRED form suppresses the indent on the following
    # paragraph, the unstarred form keeps it. That is the whole token.
    add(if (isTRUE(s$paragraph$indent_after_heading)) "\\titlespacing{" else "\\titlespacing*{",
        cmd, "}{0pt}{",
        dd_len("space", hd[[lvl]]$space_before, "lg"), "}{",
        dd_len("space", hd[[lvl]]$space_after, "sm"), "}")
  }

  add("\\usepackage{titling}")
  # titling's \maketitle opens with an empty line (\null) and 2em of space
  # above the title, so page 1 began a third of an inch or more below the top
  # margin every other page starts at -- most visible in a tight-margined
  # style with no running head on page 1 (bulletin). Both are removed, and the
  # title block starts at the top of the text block. A title page's offset
  # (\ddtitlepagetop, through \droptitle) is unaffected.
  add("\\usepackage{etoolbox}")
  # The starred \vspace*{\droptitle} goes too when there is no drop: even at
  # 0pt it pins the top of the page, so the space after it (a warning line's,
  # the title environment's own) was kept instead of being discarded there.
  add("\\makeatletter\\patchcmd{\\@maketitle}{\\null\\vskip 2em\\vspace*{\\droptitle}}",
      "{\\ifdim\\droptitle=\\z@\\else\\vspace*{\\droptitle}\\fi}{}{}\\makeatother")
  tsize <- round(base * ti$scale, 1)
  # title.align (center/left) governs the whole title block, not just the
  # title line itself, so byline/date share the same environment.
  align_env <- if (identical(ti$align, "center")) "center" else "flushleft"

  # pandoc's LaTeX template appends the subtitle to \@title at a fixed \large,
  # inheriting the title's face and color -- which is why every title.subtitle.*
  # token sat at status: port. It defines \subtitle with \providecommand, i.e.
  # only if undefined, and rmarkdown injects this preamble BEFORE that line. So
  # defining \subtitle here pre-empts pandoc's and is what makes the subtitle
  # independently styleable at all. \normalfont\mdseries resets the \bfseries
  # inherited from \pretitle.
  sub <- ti$subtitle
  ssize <- round(base * as.numeric(sub$scale %||% 1.3), 1)
  sit <- if (identical(sub$style %||% "italic", "italic")) "\\itshape" else ""
  add("\\makeatletter")
  # Capture the clean title BEFORE the subtitle is appended, so running heads
  # (\thetitle would otherwise carry the appended subtitle markup and render as
  # garbage/"0" wherever runningtitle is used).
  # The running title is \ddrtitle, captured when \title is set. titling's
  # \thetitle cannot serve: titlesec defines its own \thetitle (the current
  # section number), so a document without a subtitle ran "1" as its title.
  add("\\let\\dd@settitlebase\\title\\renewcommand{\\title}[1]{\\gdef\\ddrtitle{#1}\\dd@settitlebase{#1}}")
  add("\\newcommand{\\subtitle}[1]{\\global\\let\\ddrtitle\\@title\\apptocmd{\\@title}{\\par\\vspace{0.3em}",
      "{\\normalfont\\mdseries", head_cmd, dd_size(ssize, round(ssize * 1.35, 1)), sit, "\\color{",
      sub$color %||% "muted", "}#1\\par}}{}{}}")
  add("\\makeatother")

  # Kicker: a short eyebrow label emitted ABOVE the title, inside \pretitle's
  # alignment environment. Defaults to the sans label face so it reads as
  # furniture against the serif headline (the weekly/government/policy move).
  #
  # The text is \ddkickertext: the style's title.kicker.text by default, which
  # a document replaces with its own `kicker:` field, or removes with
  # `kicker: ""` (author.lua passes either to the template). The kicker's look
  # is always defined, so a document can add one to a style that has none.
  kick <- ti$kicker
  add("\\def\\ddkickertext{", kick$text %||% "", "}")
  ksize <- round(base * as.numeric(kick$scale %||% 0.8), 1)
  kfont <- switch(kick$font %||% "label", label = "\\ddlabelfont", heading = head_cmd, "")
  kcased <- switch(kick$case %||% "upper",
    upper = "\\MakeUppercase{\\ddkickertext}",
    lower = "\\MakeLowercase{\\ddkickertext}",
    smallcaps = "\\textsc{\\MakeLowercase{\\ddkickertext}}",
    "\\ddkickertext")
  kicker_inner <- paste0("{", kfont, dd_size(ksize, round(ksize * 1.2, 1)),
    "\\bfseries\\color{", kick$color %||% "accent", "}", kcased, "\\par}\\vskip0.35em ")
  kicker_tex <- paste0("\\ifx\\ddkickertext\\empty\\else", kicker_inner, "\\fi")
  # title.rule.position: above sets the rule over the kicker and title (compact's
  # heavy black rule), below under the title block, both in both places.
  # \titlerule takes [weight]; \rule takes {width}{height}. Build inline rather
  # than reuse dd_rule_tex(), whose output suits titlesec's after-code only.
  rpos <- ti$rule$position %||% "none"
  rule_tex <- ""
  if (!identical(rpos, "none")) {
    w <- dd_len("rule_weight", ti$rule$weight, "thick")
    # A short centered rule is a distinct design move from a full-measure one
    # (feature's masthead uses 64px), so title.rule.length overrides \linewidth.
    len <- if (!is.null(ti$rule$length)) paste0(ti$rule$length, "in") else "\\linewidth"
    rule_tex <- paste0("{\\color{", ti$rule$color %||% "rule", "}\\rule{", len, "}{", w, "}}")
  }
  # Above: inside the alignment environment, so a short rule centers with the
  # title, then a gap to the kicker or title.
  above_tex <- if (rpos %in% c("above", "both")) paste0(rule_tex, "\\par\\vskip0.6em") else ""
  # With the byline above the title, the kicker moves up with it (below).
  byline_above <- identical(ti$byline$position, "above")
  add("\\pretitle{\\begin{", align_env, "}", above_tex, if (byline_above) "" else kicker_tex,
      family_cmd(ti$family),
      dd_size(tsize, round(tsize * 1.18, 1)),
      if (identical(ti$weight, "regular")) "\\mdseries" else "\\bfseries",
      "\\color{", ti$color %||% "text", "}}")
  if (rpos %in% c("below", "both")) {
    # The rule is emitted after \end{center}, i.e. back in ordinary flush-left
    # mode. A full-measure rule fills the line so it looks centered either way,
    # but a short one would sit at the left margin without this.
    below_tex <- if (identical(align_env, "center")) paste0("\\centerline{", rule_tex, "}") else rule_tex
    add("\\posttitle{\\par\\end{", align_env, "}\\vskip0.3em", below_tex, "\\vskip0.4em}")
  } else {
    add("\\posttitle{\\par\\end{", align_env, "}\\vskip0.4em}")
  }
  # `abstract` is an environment the document class defines and pandoc emits
  # verbatim, so renewing it here takes it over completely -- the same lever as
  # \subtitle above, and why every title.abstract.* token could sit at
  # status: port. A trivlist gives symmetric margins without pulling in
  # changepage. Three label treatments, because the mockups want three:
  # demography a run-in small-caps label, compact none at all (a bold
  # standfirst), feature none (it has a deck instead).
  ab <- ti$abstract
  if (identical(ab$show %||% TRUE, FALSE)) {
    add("\\renewenvironment{abstract}{\\setbox0\\vbox\\bgroup}{\\egroup}")
  } else {
    asize <- round(base * as.numeric(ab$size %||% 0.95), 1)
    aind <- dd_len("indent", ab$indent, "none")
    # title.abstract.width narrows the block to a width, centered: the same
    # list margins, computed from the measure instead of an indent step.
    if (!is.null(ab$width)) {
      aind <- paste0("\\dimexpr(\\linewidth-", dd_len("width", ab$width, "text"), ")/2\\relax")
    }
    awt <- if (identical(ab$weight %||% "regular", "bold")) "\\bfseries" else ""
    lab <- ab$label %||% "Abstract"
    lstyle <- ab$label_style %||% "heading"
    # The heading label honors label_align / label_case / label_color, so it
    # works both plain and as the title of a boxed abstract (methods wants a
    # right-justified, all-caps, accent label inside the panel).
    lalign <- switch(ab$label_align %||% "center",
                     right = "\\raggedleft", left = "\\raggedright", "\\centering")
    lcased <- switch(ab$label_case %||% "none",
                     upper = paste0("\\MakeUppercase{", lab, "}"),
                     smallcaps = paste0("\\textsc{\\MakeLowercase{", lab, "}}"), lab)
    heading_lab <- paste0("{", lalign, "\\bfseries\\color{", ab$label_color %||% "text",
                          "}", lcased, "\\par}\\vspace{0.35em}\\noindent\\ignorespaces")
    lab_tex <- switch(lstyle,
      runin = paste0("\\noindent{\\scshape ", lab, "}\\hspace{0.7em}\\ignorespaces"),
      none  = "\\noindent\\ignorespaces",
      heading_lab)
    # title.abstract.rule draws a hairline under the block, which is how the
    # demography model separates the abstract from the body.
    arule_tex <- if (isTRUE(ab$rule)) "\\par\\vskip0.6em\\hrule height0.4pt\\vskip0.2em" else ""
    body_fmt <- paste0(dd_size(asize, round(asize * 1.4, 1)),
                       awt, "\\color{", ab$color %||% "text", "}%")
    if (isTRUE(ab$box)) {
      # Filled/bordered abstract panel; tcolorbox supplies the inset, so the
      # \list margins give way to the box padding.
      add("\\usepackage{tcolorbox}\\tcbuselibrary{skins,breakable}")
      add("\\renewenvironment{abstract}{%")
      add("  \\begin{tcolorbox}[breakable,boxrule=0.4pt,colback=", ab$background %||% "code_bg",
          ",colframe=rule,arc=1pt,left=12pt,right=12pt,top=9pt,bottom=9pt]%")
      add("  ", body_fmt)
      add("  ", lab_tex)
      add("}{\\ddkwline\\end{tcolorbox}", arule_tex, "}")
    } else {
      add("\\renewenvironment{abstract}{%")
      add("  \\list{}{\\leftmargin=", aind, "\\rightmargin=", aind, "}\\item\\relax")
      add("  ", body_fmt)
      add("  ", lab_tex)
      add("}{\\ddkwline", arule_tex, "\\endlist}")
    }
  }

  # Keywords. With an abstract, the template hands them over first
  # (\ddsetkeywords) and the abstract prints them at its end (\ddkwline),
  # inside its inset, box or closing rule, at its size but in roman, so a bold
  # standfirst does not make them bold. Without an abstract the template sets
  # them on their own (\ddkeywords). title.keywords.show: false prints none.
  kw <- ti$keywords
  add("\\def\\ddkwtext{}\\newcommand{\\ddsetkeywords}[1]{\\gdef\\ddkwtext{#1}}")
  if (identical(kw$show, FALSE)) {
    add("\\newcommand{\\ddkwline}{}\\newcommand{\\ddkeywords}[1]{}")
  } else {
    add("\\newcommand{\\ddkwline}{\\ifx\\ddkwtext\\empty\\else\\par\\vspace{0.45em}\\noindent",
        # \textmd around the keywords themselves: in a bold standfirst (compact)
        # a bare \mdseries before the label did not survive to the keywords,
        # which came out bold.
        "{\\mdseries\\upshape\\color{text}{\\itshape ", kw$label %||% "Keywords", ":}\\hspace{0.5em}",
        "\\textmd{\\upshape\\ddkwtext}}\\fi}")
    ksz <- round(base * as.numeric(ab$size %||% 0.95), 1)
    # Inset to match the abstract above it.
    kind <- if (!is.null(ab$width)) {
      paste0("\\dimexpr(\\linewidth-", dd_len("width", ab$width, "text"), ")/2\\relax")
    } else dd_len("indent", ab$indent, "none")
    add("\\newcommand{\\ddkeywords}[1]{\\par\\vspace{0.4em}{\\list{}{\\leftmargin=", kind,
        "\\rightmargin=", kind, "}\\item\\relax", dd_size(ksz, round(ksz * 1.4, 1)),
        "\\color{text}{\\itshape ", kw$label %||% "Keywords", ":}\\enspace #1\\endlist}\\par}")
  }

  # Byline and date are title furniture too: \linespread{1} so a loosely
  # leaded body does not prise the author's name from their affiliation.
  #
  # Several authors: titling defines \and as "close this tabular, open
  # another", but this \preauthor has no tabular, so every multi-author
  # document failed to compile ("Misplaced \crcr"). Inside the byline \and
  # becomes a line break with a little space, stacking the authors. A line
  # break rather than \par so it also survives an uppercase wrapper
  # (title.byline.case: upper). A single author is set exactly as before.
  # Small caps is a declaration here so it reaches every author.
  bsc <- if (identical(ti$byline$case, "smallcaps")) "\\scshape" else ""
  add("\\preauthor{\\begin{", align_env, "}\\linespread{1}\\large\\color{",
      ti$byline$color %||% "muted", "}", bsc, "\\renewcommand{\\and}{\\\\[0.4em]}}")
  add("\\postauthor{\\end{", align_env, "}}")
  # title.byline.position: above. titling sets title, byline, date in that
  # order, with hooks between them. The byline is captured as styled above and
  # set in \maketitlehooka, ahead of the title; its usual slot then swallows
  # it into a discarded box, the same lever the hidden date uses.
  add("\\predate{\\begin{", align_env, "}\\linespread{1}\\selectfont\\color{", ti$date$color %||% "muted", "}}")
  add("\\postdate{\\end{", align_env, "}}")
  # The kicker comes first, then the byline and its date, then the title: a
  # kicker left above the title would separate it from the byline. The
  # date moves up with the byline unless it is hidden.
  if (byline_above) {
    show_date <- !identical(ti$date$show, FALSE)
    add("\\makeatletter\\let\\dd@bspreauthor\\@bspreauthor\\let\\dd@bspostauthor\\@bspostauthor",
        "\\let\\dd@bspredate\\@bspredate\\let\\dd@bspostdate\\@bspostdate")
    add("\\renewcommand{\\maketitlehooka}{",
        paste0("\\ifx\\ddkickertext\\empty\\else\\begin{", align_env, "}", kicker_inner,
               "\\end{", align_env, "}\\fi"),
        "{\\dd@bspreauthor\\@author\\dd@bspostauthor}",
        if (show_date) "{\\dd@bspredate\\@date\\dd@bspostdate}" else "",
        "\\vskip0.6em}")
    add("\\preauthor{\\setbox0\\vbox\\bgroup}\\postauthor{\\egroup}")
    add("\\predate{\\setbox0\\vbox\\bgroup}\\postdate{\\egroup}\\makeatother")
  }

  # title.layout: page. The template (inst/templates/docdesigner.tex) owns the
  # structure -- a titlepage holding \maketitle and the abstract, the body on
  # the next page. The spacing around the block is look, so it is set here and
  # the template only calls these two macros. This replaces the old
  # title.page_break_after machinery (a look-ahead patched onto \maketitle and
  # an \AfterEndEnvironment{abstract} break), which existed only because the
  # preamble could not reorder the document body.
  #
  # The drop is applied through titling's \\droptitle, not a \\vspace before
  # \\maketitle: \\maketitle opens with \\newpage, so any material set ahead
  # of it lands on a page of its own and leaves a blank page in front of the
  # title. The title page takes the ddtitlepage style defined with the running
  # heads below: no folio (titlepage restarts the count at 1 for the body).
  off <- as.numeric(ti$page$offset %||% 0.25)
  add("\\newcommand{\\ddtitlepagetop}{\\addtolength{\\droptitle}{", off, "\\textheight}}")
  add("\\newcommand{\\ddtitlepagebottom}{\\vfill\\thispagestyle{ddtitlepage}}")

  # Title-page furniture, filled by the template from the document's YAML:
  # the corresponding author's contact block (author.lua builds it), a warning
  # line ("DRAFT: DO NOT CIRCULATE") between hairlines, and acknowledgements.
  # On a title page they stack at the foot, under \ddtitlepagebottom's \vfill.
  # In the header layout the warning sits above the title and the contact
  # details and acknowledgements become \ddtitlenote, an unnumbered note at the
  # foot of page 1.
  fsize <- round(base * 0.9, 1); flead <- round(fsize * 1.35, 1)
  add("\\newcommand{\\ddcontact}[1]{\\par\\begin{", align_env, "}", dd_size(fsize, flead),
      "\\color{text}#1\\end{", align_env, "}\\par}")
  # The warning is one box: rule, gap, text, the same gap, rule. Built from
  # separate paragraphs, the gaps counted from the baselines, so the space
  # above the capitals was larger than the space below them. Here the text is
  # boxed first ([t]: its height is the first line's, its depth the rest), and
  # each gap is measured from the ink.
  wgap <- paste0(round(fsize * 0.6, 1), "pt")
  add("\\newsavebox{\\ddwarnbox}")
  add("\\newcommand{\\ddwarning}[1]{\\par\\vspace{0.6em}",
      "\\sbox{\\ddwarnbox}{\\parbox[t]{\\linewidth}{\\centering\\ddlabelfont", dd_size(fsize, flead),
      "\\bfseries\\color{accent}#1}}",
      "\\noindent\\vbox{\\hsize=\\linewidth{\\color{rule}\\hrule height0.4pt}\\vskip", wgap,
      "\\hbox to\\linewidth{\\usebox{\\ddwarnbox}}\\vskip", wgap,
      "{\\color{rule}\\hrule height0.4pt}}\\par\\vspace{0.6em}}")
  add("\\newcommand{\\ddacklabel}{{\\bfseries Acknowledgements.}\\enspace}")
  add("\\newcommand{\\ddacknowledgements}[1]{\\par{", dd_size(fsize, flead),
      "\\color{text}\\setlength{\\parindent}{0pt}\\setlength{\\parskip}{0.3em}",
      "\\ddacklabel #1\\par}}")
  # Ragged right: justified in a narrow column, an email address with no break
  # points was letter-spaced across the whole line.
  add("\\newcommand{\\ddtitlenote}[1]{{\\let\\thefootnote\\relax\\footnotetext{\\raggedright #1}}}")

  # Thesis title page and front matter (title.layout: thesis). The template
  # owns the order; these macros own the look, from the title tokens. The
  # title page is single-spaced whatever the body's spacing, as graduate
  # offices expect. Empty arguments print nothing.
  tcase <- switch(ti$case %||% "none",
    upper = "\\MakeUppercase{#1}", smallcaps = "\\textsc{#1}", "#1")
  twt <- if (identical(ti$weight, "regular")) "\\mdseries" else "\\bfseries"
  bsize <- round(base * 1.2, 1)
  add("\\newcommand{\\ddifempty}[3]{\\if\\relax\\detokenize{#1}\\relax#2\\else#3\\fi}")
  add("\\newcommand{\\ddthesistitlepagestart}{\\linespread{1}\\selectfont\\thispagestyle{empty}",
      "\\vspace*{", round(as.numeric(ti$page$offset %||% 0.25) * 0.5, 3), "\\textheight}}")
  add("\\newcommand{\\ddthesistitle}[1]{{", family_cmd(ti$family), dd_size(tsize, round(tsize * 1.25, 1)),
      twt, "\\color{", ti$color %||% "text", "}", tcase, "\\par}}")
  add("\\newcommand{\\ddthesissubtitle}[1]{\\vspace{0.6em}{\\normalfont", dd_size(ssize, round(ssize * 1.3, 1)),
      sit, "\\color{", sub$color %||% "muted", "}#1\\par}}")
  add("\\newcommand{\\ddthesisby}[1]{\\vspace{3em}{", dd_size(bsize, round(bsize * 1.3, 1)), " by\\par}",
      "\\vspace{1.2em}{", dd_size(bsize, round(bsize * 1.4, 1)), "\\bfseries #1\\par}}")
  add("\\newcommand{\\ddthesisstatement}[4]{{\\linespread{1}\\selectfont",
      "\\ddifempty{#1}{}{#1\\par\\vspace{0.8em}}",
      "\\ddifempty{#2}{}{#2\\par\\vspace{1.6em}}",
      "\\ddifempty{#3}{}{#3\\par\\vspace{0.8em}}",
      "\\ddifempty{#4}{}{#4\\par}}}")
  add("\\newcommand{\\ddsignatures}[1]{\\par\\vspace{2.5em}{\\linespread{1}\\selectfont",
      "\\noindent{\\small Approved by}\\par #1}}")
  add("\\newcommand{\\ddsignature}[2]{\\par\\vspace{2.6em}\\noindent\\hfill",
      "\\begin{minipage}[t]{3.2in}\\rule{\\linewidth}{0.4pt}\\par\\vspace{0.15em}{\\small ",
      "\\ddifempty{#1}{#2}{#1\\ddifempty{#2}{}{, #2}}}\\end{minipage}\\hspace{0.3in}",
      "\\begin{minipage}[t]{1.3in}\\rule{\\linewidth}{0.4pt}\\par\\vspace{0.15em}{\\small Date}",
      "\\end{minipage}\\par}")
  add("\\newcommand{\\ddcopyrightpage}[1]{\\clearpage\\thispagestyle{empty}\\null\\vfill",
      "\\begin{center}\\linespread{1}\\selectfont #1\\end{center}\\vfill\\clearpage}")
  # A front-matter section: its own page, unnumbered, listed in the contents.
  add("\\newcommand{\\ddfrontsection}[2]{\\clearpage\\section*{#1}\\addcontentsline{toc}{section}{#1}#2\\par}")

  # title.case / title.byline.case.
  #
  # These transform the title/author AS THEY ARE SET, by wrapping the \\title
  # and \\author commands, rather than by rewriting \\\\title afterwards. That is
  # not a stylistic choice -- rewriting \\\\title uppercases the SUBTITLE too,
  # because pandoc appends the subtitle to \\\\title (see the \\subtitle block
  # above) and the engine colors it \\color{muted}. Uppercasing that block asks
  # xcolor for a color named MUTED and the build dies at \\maketitle. Wrapping
  # the setter sees only the clean title text. The engine already had to solve
  # this once, which is what \\ddrtitle upstream is for.
  #
  # This works only because rmarkdown injects this preamble BEFORE pandoc's
  # \\title{}/\\author{} lines, so the redefinition is in place when they run.
  case_patch <- function(target, case) {
    if (is.null(case) || identical(case, "none")) return(invisible(NULL))
    inner <- switch(case,
      upper     = "\\MakeTextUppercase{#1}",
      # \\textsc alone, not \\textsc{\\MakeTextLowercase{..}} as the heading code
      # does. An author field carries more than a name -- sociology's is
      # "Joseph N. Cohen \\\\ \\emph{Meridian University}" -- and lowercasing the
      # lot rendered the affiliation as "meridian university", which reads as
      # a typo. Small caps over the text as written keeps proper nouns
      # capitalized, which is the conventional byline look anyway.
      smallcaps = "\\textsc{#1}",
      NULL)
    if (is.null(inner)) return(invisible(NULL))
    saved <- paste0("\\dd@set", target)
    add("\\usepackage{textcase}")
    add("\\makeatletter\\let", saved, "\\", target,
        "\\renewcommand{\\", target, "}[1]{", saved, "{", inner, "}}\\makeatother")
  }
  case_patch("title",  ti$case)
  # Small caps is applied in \preauthor (above), so it survives an \and.
  if (!identical(ti$byline$case, "smallcaps")) case_patch("author", ti$byline$case)

  # title.date.show: false swallows the date block into a discarded vbox, the
  # same lever the abstract uses. Clearing \\date{} instead would also empty
  # \\thedate, which running heads may still want.
  if (identical(ti$date$show, FALSE)) {
    add("\\predate{\\setbox0\\vbox\\bgroup}")
    add("\\postdate{\\egroup}")
  }

  if (isTRUE(ty$microtype)) add("\\usepackage{microtype}")
  add("\\usepackage{booktabs}")
  # Float placement. LaTeX's defaults (a float may take at most 70% of a page
  # top, and a page under 50% floats becomes a float-only page) were set for
  # 1980s figures. With short tables and figures both floating, they left
  # pages holding a table and a figure centered in white space while the text
  # resumed overleaf. These are the usual journal-class values.
  # A page of floats alone starts at the top, as journals set it; LaTeX's
  # default centers them, leaving a table adrift mid-page.
  add("\\makeatletter\\setlength{\\@fptop}{0pt}\\setlength{\\@fpbot}{0pt plus 1fil}",
      "\\setlength{\\@dblfptop}{0pt}\\setlength{\\@dblfpbot}{0pt plus 1fil}\\makeatother")
  add("\\renewcommand{\\topfraction}{0.85}\\renewcommand{\\bottomfraction}{0.6}",
      "\\renewcommand{\\textfraction}{0.1}\\renewcommand{\\floatpagefraction}{0.85}",
      "\\setcounter{topnumber}{3}\\setcounter{totalnumber}{4}")
  add("\\renewcommand{\\arraystretch}{", s$table$row_stretch, "}")
  add("\\setlength{\\parindent}{", dd_len("indent", s$paragraph$indent, "none"), "}")
  add("\\setlength{\\parskip}{", dd_len("space", s$paragraph$spacing, "sm"), "}")
  add("\\linespread{", ty$line_height, "}")

  # --- Code + reference spacing (unconditional; strict improvements) ---------
  # Listings keep single leading regardless of the body line_height, so a
  # loosely-leaded style (essay/journal) does not double-space its code.
  add("\\AtBeginEnvironment{Highlighting}{\\linespread{1}\\selectfont}")
  add("\\AtBeginEnvironment{verbatim}{\\linespread{1}\\selectfont}")
  add("\\ifdef{\\Verbatim}{\\AtBeginEnvironment{Verbatim}{\\linespread{1}\\selectfont}}{}")
  # Pandoc's CSL reference list separated entries by a full blank line, which
  # reads as an enormous gap; tighten it to an even, modest space. Guarded so
  # it is inert when a document has no bibliography.
  #
  # The template's CSLReferences sets \itemsep to the CSL style's entry
  # spacing -- usually a whole line -- INSIDE the list's own setup, after any
  # hook at the start of the environment has run, so an earlier
  # \AtBeginEnvironment fix silently stopped working when pdf_document() moved to the
  # package template. Redefining the environment at begin-document, after the
  # template's definition, is the only reliable place.
  add("\\AtBeginDocument{\\ifcsname CSLReferences\\endcsname\\renewenvironment{CSLReferences}[2]",
      "{\\begin{list}{}{\\setlength{\\itemindent}{0pt}\\setlength{\\leftmargin}{0pt}",
      "\\setlength{\\parsep}{0pt}\\ifodd #1\\setlength{\\leftmargin}{\\cslhangindent}",
      "\\setlength{\\itemindent}{-1\\cslhangindent}\\fi",
      "\\setlength{\\itemsep}{0.35\\baselineskip}\\setlength{\\parskip}{0pt}}}{\\end{list}}\\fi}")

  # Wrap long code lines so listings never overflow the measure (especially the
  # narrow two-column body in compact). fvextra augments pandoc's fancyvrb.
  add("\\usepackage{fvextra}")
  add("\\fvset{breaklines=true,breakanywhere=true,breaksymbolleft={}",
      if (isTRUE(s$code$line_numbers)) ",numbers=left,numbersep=6pt" else "", "}")
  # \\fvset governs FANCYVRB environments only. With code.highlight: none pandoc
  # emits LaTeX's built-in `verbatim`, which is not one of them and ignores
  # breaklines entirely -- so long code lines simply ran off the measure. Ten of
  # the twelve styles set highlight: none, but it was invisible until weekly,
  # whose two columns are narrow enough that the overflow landed on top of the
  # neighboring column instead of quietly in the margin.
  #
  # Recasting `verbatim` as a fancyvrb Verbatim brings it under \\fvset. Options
  # are left empty on purpose so it inherits whatever \\fvset just set, rather
  # than duplicating the list and letting the two drift.
  # Options are stated explicitly rather than left empty to inherit \\fvset:
  # the inheriting form did not take, and an explicit list is one less thing
  # to be wrong about.
  # Deferred to \\AtBeginDocument. The same command in the preamble compiled
  # fine and did nothing: something loaded after our header-includes was
  # redefining `verbatim` again afterwards. Running at begin-document puts this
  # last, and it is declared BEFORE the tcolorbox wrapper below so the recast
  # happens before the panel wraps it. Verified in isolation first -- the
  # technique itself was never the problem.
  add("\\AtBeginDocument{\\RecustomVerbatimEnvironment{verbatim}{Verbatim}",
      "{breaklines=true,breakanywhere=true,breaksymbolleft={}}}")

  # --- Code panel: tint / border behind code blocks -------------------------
  # tcolorbox's \tcolorboxenvironment wraps an existing environment; guarded by
  # \ifcsname so it fires only for the code env a document actually uses
  # (Shaded when highlighted, verbatim/Verbatim when plain). code_bg role must
  # be defined by the style when code.background points at it.
  cb <- s$code
  if (!is.null(cb$background) || isTRUE(cb$border)) {
    add("\\usepackage{tcolorbox}\\tcbuselibrary{skins,breakable}")
    cbg   <- if (!is.null(cb$background)) cb$background else "white"
    crule <- if (isTRUE(cb$border)) "0.5pt" else "0pt"
    copts <- paste0("breakable,boxrule=", crule, ",colback=", cbg,
                    ",colframe=rule,arc=1pt,boxsep=1pt,left=6pt,right=6pt,top=5pt,bottom=5pt")
    for (env in c("Shaded", "verbatim", "Verbatim")) {
      add("\\AtBeginDocument{\\ifcsname ", env, "\\endcsname\\tcolorboxenvironment{",
          env, "}{", copts, "}\\fi}")
    }
  }

  # --- Figure and table captions --------------------------------------------
  # Ten styles declare figure.caption.* / table.caption.*; none of it rendered.
  # The caption package owns all of this cleanly. Caption REPOSITIONING (above
  # vs below the float) is deliberately not here -- it needs floatrow, which
  # interacts badly with two-column floats, so it is a separate batch.
  fc <- s$figure$caption
  if (length(fc)) {
    add("\\usepackage{caption}")
    # caption's font= runs a KEYWORD parser over its value, so arbitrary LaTeX
    # cannot be passed there in any form -- neither mixed with keywords nor
    # alone. It expands the first token inside \\csname and fails with
    # "Missing \\endcsname inserted". \\DeclareCaptionFont is the package's
    # documented escape hatch for exactly this: name a bundle of raw
    # declarations, then refer to it by that name.
    fnt <- character()
    if (!is.null(fc$color)) fnt <- c(fnt, paste0("\\color{", fc$color, "}"))
    if (!is.null(fc$size)) {
      csz <- round(base * as.numeric(fc$size), 1)
      fnt <- c(fnt, dd_size(csz, round(csz * 1.2, 1)))
    }
    if (identical(fc$family, "heading")) fnt <- c(fnt, head_cmd)
    if (identical(fc$family, "mono"))    fnt <- c(fnt, "\\ttfamily")
    opts <- character()
    if (length(fnt)) {
      add("\\DeclareCaptionFont{ddcapfont}{", paste(fnt, collapse = ""), "}")
      opts <- c(opts, "font=ddcapfont")
    }
    lab <- switch(fc$label_style %||% "",
      bold = "labelfont=bf", italic = "labelfont=it", smallcaps = "labelfont=sc",
      # plain: the caption package's own label ("Figure 1:"), as LaTeX sets it.
      none = "labelformat=empty", plain = "", "")
    if (nzchar(lab)) opts <- c(opts, lab)
    if (identical(fc$align, "center")) opts <- c(opts, "justification=centering")
    if (identical(fc$align, "left"))   opts <- c(opts, "justification=raggedright")
    if (length(opts)) add("\\captionsetup[figure]{", paste(opts, collapse = ","), "}")
    # Table captions take the same label style, size and color, so a style's
    # two kinds of caption agree. They are also held to a readable width,
    # centered over the table: at the full measure, a long caption ran far
    # wider than a narrow table and wrapped awkwardly.
    topts <- setdiff(opts, c("justification=raggedright", "justification=centering"))
    add("\\captionsetup[table]{", paste(c(topts, "width=0.85\\linewidth", "justification=centering"),
                                       collapse = ","), "}")
    # Caption ABOVE a figure is a relocation, not a spacing change: pandoc
    # emits \caption after \includegraphics, and the caption package's
    # position= only adjusts the skip. floatrow actually moves it.
    #
    # floatrow is the one package here with a real interaction risk -- it and
    # two-column floats do not get along. That risk is closed by construction
    # rather than by hope: every style asking for "above" (classic, demography,
    # sociology, government) is single-column, and both two-column styles
    # (compact, weekly) want "below" or say nothing. Gating on "above"
    # means floatrow is never loaded where a table* float can meet it.
    if (identical(fc$position, "above")) {
      add("\\usepackage{floatrow}")
      add("\\floatsetup[figure]{capposition=top}")
      # floatrow governs EVERY float, and its default puts captions below.
      # Single-column tables are floats too now (tables.lua), so without this
      # loading floatrow for figures silently moved every table caption under
      # its table, against table.caption.position.
      tcap <- if (identical(s$table$caption$position, "below")) "bottom" else "top"
      add("\\floatsetup[table]{capposition=", tcap, "}")
    }
  }

  # --- Body typography, tables, footnotes ------------------------------------
  # Small independent tokens the styles declared and the engine ignored.
  if (identical(ty$justification, "ragged-right")) {
    # ragged2e's \RaggedRight sets \parindent to its own \RaggedRightParindent,
    # 0pt by default, which silently dropped paragraph.indent.
    add("\\usepackage{ragged2e}\\setlength{\\RaggedRightParindent}{",
        dd_len("indent", s$paragraph$indent, "none"), "}\\RaggedRight")
  }
  if (identical(ty$hyphenation, FALSE)) {
    add("\\hyphenpenalty=10000\\exhyphenpenalty=10000")
  } else if (identical(s$page$columns %||% 1, 2L) || identical(as.numeric(s$page$columns %||% 1), 2)) {
    # Justified type in a narrow column leaves loose lines when hyphenation
    # is costly. Cheaper hyphens and a little emergency stretch close them up.
    if (!identical(ty$justification, "ragged-right")) {
      add("\\hyphenpenalty=20\\exhyphenpenalty=20\\setlength{\\emergencystretch}{0.8em}")
    }
  }
  # Two-column furniture: the gap between columns and a hairline in it.
  if (!is.null(s$page$gutter)) add("\\setlength{\\columnsep}{", dd_len("gutter", s$page$gutter, "md"), "}")
  if (isTRUE(s$page$column_rule)) {
    # Recent LaTeX colors the column rule through \columnseprulecolor; older
    # kernels have no such hook, so the rule is colored by patching the
    # two-column output routine instead.
    add("\\setlength{\\columnseprule}{0.4pt}\\makeatletter\\ifdefined\\columnseprulecolor",
        "\\renewcommand{\\columnseprulecolor}{\\color{rule}}\\else",
        "\\patchcmd{\\@outputdblcol}{\\vrule\\@width\\columnseprule}",
        "{{\\color{rule}\\vrule\\@width\\columnseprule}}{}{}\\fi\\makeatother")
  }

  # --- Figures --------------------------------------------------------------
  # figure.placement: the default float position for figures. pandoc's template
  # sets htbp; a style may prefer one.
  fg <- s$figure
  if (!is.null(fg$placement)) {
    add("\\makeatletter\\def\\fps@figure{",
        c(here = "!htbp", top = "tbp", bottom = "btp", page = "p")[[fg$placement]], "}\\makeatother")
  }
  # figure.width: the default image width. The template's own default is the
  # natural width capped at the measure; a width the document sets wins.
  if (!is.null(fg$width)) {
    add("\\AtBeginDocument{\\setkeys{Gin}{width=", dd_len("width", fg$width, "full"), "}}")
  }
  # figure.style: ruled sets a rule above and below the image; inset sets it
  # in a light frame. inst/engine/figure.lua wraps each figure's CONTENTS in
  # \ddfigstart ... \ddfigend: a hook on the figure environment would wrap the
  # float itself, and a float inside a box is a LaTeX error. The caption stays
  # outside the frame.
  if (identical(fg$style, "ruled")) {
    add("\\newcommand{\\ddfigstart}{{\\color{rule}\\hrule height0.4pt}\\vskip0.6em}")
    add("\\newcommand{\\ddfigend}{\\par\\vskip0.4em{\\color{rule}\\hrule height0.4pt}}")
  } else if (identical(fg$style, "inset")) {
    add("\\usepackage{tcolorbox}\\tcbuselibrary{skins}")
    add("\\newenvironment{ddfigframe}{\\begin{tcolorbox}[enhanced,colback=white,colframe=rule,",
        "boxrule=0.4pt,arc=0pt,left=6pt,right=6pt,top=6pt,bottom=6pt,halign=center]}{\\end{tcolorbox}}")
    add("\\newcommand{\\ddfigstart}{\\begin{ddfigframe}}\\newcommand{\\ddfigend}{\\end{ddfigframe}}")
  }
  # Oldstyle figures are a font FEATURE, not a face. Applying it at
  # begin-document re-selects the current family with the feature added,
  # which avoids rebuilding every \newfontfamily declaration above.
  if (identical(ty$numbers, "oldstyle")) {
    add("\\AtBeginDocument{\\addfontfeature{Numbers=OldStyle}}")
  }
  # Table setup lives in one macro, \ddtablesetup, rather than in a longtable
  # hook alone: two-column styles never emit a longtable (tables.lua
  # rewrites every table as a float), so a longtable-only hook left
  # compact and weekly setting tables at full body size. The filter calls
  # \ddtablesetup inside each table* it writes.
  tb <- s$table
  tsetup <- character()
  if (!is.null(tb$size)) {
    tsz <- round(base * as.numeric(tb$size), 1)
    tsetup <- c(tsetup, dd_size(tsz, round(tsz * 1.2, 1)))
  }
  # table.style: zebra shades alternate body rows, in table.zebra_color or a
  # light wash of the rule color; grid draws its rules in the rule color.
  zebra <- tb$zebra_color %||% (if (identical(tstyle, "zebra")) "rule!15" else NULL)
  # A style with its own rules has every table written by tables.lua, which
  # shades rows itself, in groups (dd-table-zebra, set by pdf_document()). Only a
  # booktabs style, whose long tables pandoc writes, shades with \rowcolors.
  if (!is.null(zebra) && identical(tstyle, "booktabs")) {
    # rowcolors starts shading at the first BODY row: the header sits between
    # \toprule and \midrule and must not be tinted.
    tsetup <- c(tsetup, paste0("\\rowcolors{2}{}{", zebra, "}"))
  }
  if (identical(tstyle, "grid")) tsetup <- c(tsetup, "\\arrayrulecolor{rule}")
  # The table filter writes its own longtables for styles with their own
  # rules, after pandoc has decided the document has no tables of its own.
  add("\\usepackage{longtable,array,calc}")
  add("\\newcommand{\\ddtablesetup}{", paste(tsetup, collapse = ""), "}")
  # longtable keeps each table's column widths in the .aux file under a number
  # it does not advance for a table without a caption (an empty \LTcaptype,
  # which is what pandoc writes). All of them then share one entry, and a table
  # takes the widths of a later one and can run off the page. Advance it here.
  add("\\AtBeginEnvironment{longtable}{\\ddtablesetup\\ifx\\LTcaptype\\empty",
      "\\stepcounter{LT@tables}\\fi}")
  fn <- s$footnotes
  # A footnote stays on one page. LaTeX will otherwise carry the tail of a
  # long note -- the first-page correspondence and acknowledgements note
  # especially -- over to the next page.
  add("\\interfootnotelinepenalty=10000")
  # And it sits at the foot of the page. article uses \raggedbottom, so on a
  # page that ends early the notes floated up under the last line of text.
  add("\\usepackage[bottom]{footmisc}")
  if (!is.null(fn$size)) {
    fsz <- round(base * as.numeric(fn$size), 1)
    # \@setfontsize is the documented way to redefine a size command. This
    # also reaches anything else using \footnotesize, which in practice is
    # little now that captions carry their own size token.
    add("\\makeatletter\\renewcommand\\footnotesize{\\linespread{1}\\@setfontsize\\footnotesize{",
        fsz, "}{", round(fsz * 1.2, 1), "}}\\makeatother")
  }
  if (identical(fn$numbering, "symbol")) {
    add("\\renewcommand{\\thefootnote}{\\fnsymbol{footnote}}")
  }

  # --- Quote block ----------------------------------------------------------
  # quote.{indent,style,color,rule} were declared by six shipped styles and
  # rendered by none of them -- the tokens validated, then were silently
  # dropped. Everything here is gated on a token actually being set, so a
  # style that says nothing about quotes keeps LaTeX's stock quote exactly.
  q <- s$quote
  if (length(q)) {
    # No first-line indent inside a quotation: its paragraphs (and an
    # attribution line) align with its own left edge.
    qpre <- paste0(
      if (!is.null(q$color)) paste0("\\color{", q$color, "}") else "",
      if (identical(q$style, "italic")) "\\itshape" else "",
      "\\setlength{\\parindent}{0pt}")
    add("\\AtBeginEnvironment{quote}{", qpre, "}")
    # A left accent bar needs a frame, not an indent. tcolorbox's blanker
    # skin draws nothing but the single borderline, so the quote keeps its
    # ordinary look and gains only the rule.
    if (isTRUE(q$rule) || !is.null(q$indent)) {
      # Quotation insets are deeper than the paragraph-indent scale: at
      # md = 1em a roman quotation was set in exactly as far as an indented
      # paragraph, and read as one.
      qind <- c(none = "0pt", sm = "1.25em", md = "2em", lg = "3em")[[q$indent %||% "md"]]
      if (isTRUE(q$rule)) {
        # A ruled quotation is marked by its rule; the inset is only the gap
        # between rule and text, so it keeps the ordinary indent steps.
        qind <- dd_len("indent", q$indent, "md")
        add("\\usepackage{tcolorbox}\\tcbuselibrary{skins,breakable}")
        add("\\AtBeginDocument{\\tcolorboxenvironment{quote}{blanker,breakable,",
            "left=", qind, ",right=0pt,top=2pt,bottom=2pt,",
            "borderline west={2pt}{0pt}{accent}}}")
      } else {
        add("\\AtBeginDocument{\\renewenvironment{quote}",
            "{\\list{}{\\setlength{\\leftmargin}{", qind, "}",
            "\\setlength{\\rightmargin}{", qind, "}}\\item\\relax}",
            "{\\endlist}}")
      }
    }
  }

  # --- Callout --------------------------------------------------------------
  # An emphasis block, written as a fenced div (::: {.callout title="..."}).
  # inst/engine/callout.lua turns the div into \begin{ddcallout}{<title>}, so
  # the environment is always defined, whatever the style declares: a document
  # carrying a callout must render in every style. The fill is a tint of
  # callout.color into white, so it follows the style's palette.
  co <- s$callout %||% list()
  ccol <- co$color %||% "accent"
  ctint <- as.numeric(co$tint %||% 8)
  cfill <- if (ctint > 0) paste0(ccol, "!", ctint, "!white") else "white"
  cw <- dd_len("rule_weight", co$rule, "thick")
  csize <- round(base * as.numeric(co$size %||% 0.95), 1)
  cpad <- "left=10pt,right=10pt,top=7pt,bottom=7pt"
  cbox <- switch(co$style %||% "filled",
    ruled = paste0("blanker,breakable,left=11pt,right=0pt,top=2pt,bottom=2pt,",
                   "borderline west={", cw, "}{0pt}{", ccol, "}"),
    boxed = paste0("enhanced,breakable,colback=", cfill, ",colframe=", ccol,
                   ",boxrule=", cw, ",arc=1pt,", cpad),
    plain = "blanker,breakable,left=1.2em,right=1.2em,top=2pt,bottom=2pt",
    paste0("enhanced,breakable,frame hidden,colback=", cfill, ",arc=0pt,", cpad))
  # Small caps are set at regular weight: few faces ship bold small caps, and
  # without them LaTeX falls back to plain lowercase, silently.
  ctwt <- if (identical(co$title$case, "smallcaps")) "" else "\\bfseries"
  ctcase <- switch(co$title$case %||% "upper",
    upper = "\\MakeUppercase{#1}", smallcaps = "\\textsc{\\MakeLowercase{#1}}", "#1")
  add("\\usepackage{tcolorbox}\\tcbuselibrary{skins,breakable}")
  add("\\newenvironment{ddcallout}[1]{%")
  add("  \\par\\addvspace{0.8em}\\begin{tcolorbox}[", cbox, ",before skip=0pt,after skip=0pt]%")
  add("  ", dd_size(csize, round(csize * 1.4, 1)), "\\setlength{\\parskip}{0.4em}%")
  add("  \\ifx\\relax#1\\relax\\else{\\ddlabelfont", ctwt, "\\small\\color{",
      co$title$color %||% ccol, "}", ctcase, "\\par}\\vspace{0.3em}\\fi\\noindent\\ignorespaces")
  add("}{\\end{tcolorbox}\\par\\addvspace{0.8em}}")

  # --- Running-head values and draft markup --------------------------------
  hf_vals <- unlist(lapply(c("header", "footer"), function(w)
    lapply(c("left", "center", "right"), function(p) s$header_footer[[w]][[p]] %||% "none")))
  if ("folio" %in% hf_vals) add("\\usepackage{lastpage}")
  # \\ddversion is filled in per render by pdf_document()'s pre-processor (git short
  # hash); \\ddstampdate likewise. Both default to something printable.
  add("\\providecommand{\\ddversion}{}\\providecommand{\\ddstampdate}{\\today}")
  # The title in the stamp is the shortened title pdf_document()'s pre-processor
  # defines (\\ddstamptitle), else the running title: a full long title wraps
  # in the foot and runs into the folio.
  add("\\newcommand{\\ddstamp}{{\\def\\\\{ }\\ifcsname ddstamptitle\\endcsname\\ddstamptitle",
      "\\else\\ifcsname ddrtitle\\endcsname\\ddrtitle\\else\\thetitle\\fi\\fi",
      "\\ifx\\ddversion\\empty\\else\\enspace\\textperiodcentered\\enspace v\\ddversion\\fi",
      "\\enspace\\textperiodcentered\\enspace\\ddstampdate}}")
  # header_footer.section_chars: the head names the section a page serves:
  # the first level-1 section that starts on the page, else the last one
  # started before it. headings.lua defines each section's (numbered, cut)
  # title and drops a \\label after its heading; the head compares their pages.
  # Labels, not marks: lineno, longtable and margin notes each run passes of
  # the output routine, which shift TeX's marks against the pages they belong
  # to. A label records the page it is shipped on. It settles on the second
  # LaTeX pass, which every render makes.
  if (!is.null(s$header_footer$section_chars)) {
    add("\\usepackage{refcount}\\makeatletter",
        "\\def\\dd@secn{0}\\newcount\\dd@k\\newcount\\dd@eq\\newcount\\dd@lt",
        "\\newcommand{\\ddsectitle}[2]{\\expandafter\\gdef\\csname dd@sect@#1\\endcsname{#2}\\xdef\\dd@secn{#1}}",
        "\\newcommand{\\ddsecanchor}[1]{\\label{ddsec-#1}\\nobreak}",
        "\\newcommand{\\ddsectionhead}{{\\dd@eq=0 \\dd@lt=0 \\dd@k=1 ",
        "\\loop\\ifnum\\dd@k>\\dd@secn\\relax\\else",
        "\\edef\\dd@pg{\\getpagerefnumber{ddsec-\\the\\dd@k}}",
        "\\ifnum\\dd@pg=\\value{page}\\ifnum\\dd@eq=0 \\dd@eq=\\dd@k\\fi\\fi",
        "\\ifnum\\dd@pg<\\value{page}\\dd@lt=\\dd@k\\fi",
        "\\advance\\dd@k by 1 \\repeat",
        "\\ifnum\\dd@eq>0 \\dd@lt=\\dd@eq\\fi",
        "\\ifnum\\dd@lt>0 \\csname dd@sect@\\the\\dd@lt\\endcsname\\fi}}",
        "\\makeatother")
  }
  add(dd_markup_preamble(s))

  # Drop cap. The package only defines \\lettrine; choosing WHICH paragraph
  # gets it is done by inst/engine/drop-cap.lua, because a preamble has no
  # hook for "the first paragraph of the body".
  if (!is.null(s$paragraph$drop_cap$lines)) add("\\usepackage{lettrine}")

  add("\\usepackage{fancyhdr}\\pagestyle{fancy}\\fancyhf{}")
  slot <- c(left = "L", center = "C", right = "R")
  # header_footer.alternate: under twoside, `right` is the outer edge on every
  # page and `left` the inner, so a folio or a section claim sits where the eye
  # meets it when the pages are turned.
  if (isTRUE(s$header_footer$alternate) && isTRUE(s$page$twoside)) {
    slot <- c(left = "LO,RE", center = "C", right = "RO,LE")
  }
  # LaTeX's default \headheight (12pt) is too small for a populated running
  # head, and fancyhdr warns and overprints. Only widen it when a header is
  # actually declared, so header-less styles keep their existing text block;
  # \topmargin absorbs the extra so the body does not shift down.
  hdr_on <- any(vapply(names(slot), function(p) {
    !identical(s$header_footer$header[[p]] %||% "none", "none")
  }, logical(1)))
  if (hdr_on) {
    # 14pt was not enough. Several styles set a TWO-line running head (author
    # over affiliation), and fancyhdr then asks for ~21pt and overprints until
    # it gets it. Scaling with the base size covers both one- and two-line
    # heads across the 8-12pt range the schema allows; @topmargin absorbs the
    # difference so the text block does not move.
    hh <- max(14, round(base * 2.4, 1))
    add("\\setlength{\\headheight}{", hh, "pt}",
        "\\addtolength{\\topmargin}{", -(hh - 12), "pt}")
  }
  # titling's \thetitle/\theauthor stay live outside \maketitle. \rightmark is
  # the article-class running mark \sectionmark updates (article has no
  # \leftmark tracking); "surname" has no name-parsing yet, so it falls back
  # to the full \theauthor like "author" until that's worth splitting out.
  hf_content <- function(what) switch(what,
    page = "\\thepage",
    title = ,
    runningtitle = "\\ifcsname ddrtitle\\endcsname\\ddrtitle\\else\\thetitle\\fi",
    # \and only means something inside titling's byline tabular; in a running
    # head several authors become a comma-separated list instead.
    author = ,
    surname = "{\\def\\and{, }\\theauthor}",
    section = "\\ifdefined\\ddsectionhead\\ddsectionhead\\else\\rightmark\\fi",
    # folio: page of pages. stamp: running title, version and date, so a
    # printout can be matched to its source (pdf(version = )).
    folio = "\\thepage\\,/\\,\\pageref*{LastPage}",
    stamp = "\\ddstamp",
    "\\thepage")
  hfill <- s$header_footer$header$fill
  # Plain running heads and feet are muted unless a style names an ink; a
  # filled band defaults to text ink (and usually names a knockout).
  hink <- s$header_footer$header$color %||% "muted"
  fink <- s$header_footer$footer$color %||% "muted"
  # The head/foot declarations are built by one function and emitted more than
  # once: into the fancy style here, and into the plain style that page 1 uses
  # when first_page is header or folio. Built separately, the page-1 copy
  # drifted -- it rebuilt plain text heads and so dropped the masthead band
  # weekly and government ask for on page 1.
  #
  # folio_only keeps just the slots that hold the page number: page 1 under
  # first_page: folio carries its folio (and its band) but no running title,
  # which would only repeat the title set directly below it.
  build_hf <- function(folio_only = FALSE) {
    keep <- function(what) !identical(what, "none") &&
      (!folio_only || what %in% c("page", "folio", "stamp"))
    out <- character()
    for (pos in names(slot)) {
      hwhat <- s$header_footer$header[[pos]] %||% "none"
      if (keep(hwhat) && is.null(hfill)) {
        out <- c(out, paste0("\\fancyhead[", slot[[pos]], "]{\\small\\color{", hink, "}",
                             hf_content(hwhat), "}"))
      }
      fwhat <- s$header_footer$footer[[pos]] %||% "none"
      if (keep(fwhat)) {
        out <- c(out, paste0("\\fancyfoot[", slot[[pos]], "]{\\small\\color{", fink, "}",
                             hf_content(fwhat), "}"))
      }
    }
    if (!is.null(hfill)) out <- c(out, band_cmd(folio_only))
    out
  }

  # --- Full-bleed masthead band ---------------------------------------------
  # header.fill turns the running head into a color band spanning the whole
  # PAPER width, not the text block -- the Economist flag, a government
  # masthead. fancyhdr can only lay type inside the text measure, so the band
  # is drawn by one \\fancyhead[L] box that starts at the paper edge:
  # back out by (\\oddsidemargin + 1in), which is exactly the distance from the
  # paper edge to the text block, then draw a \\paperwidth-wide box and re-indent
  # the contents by the same amount so the type still aligns with the body.
  #
  # All three slots go inside that single box, so the per-slot loop above is
  # skipped when a fill is set -- otherwise fancyhdr would also typeset them
  # separately, on top of the band.
  #
  # header.bleed: false keeps the band to the text measure instead (government:
  # a bar aligned with the text block), with a small inset for the type.
  band_cmd <- function(folio_only = FALSE) {
    hcol  <- s$header_footer$header$color %||% "text"
    bleed <- !identical(s$header_footer$header$bleed, FALSE)
    bandh <- round(base * 2.0, 1)
    cont  <- vapply(c("left", "center", "right"), function(p) {
      w <- s$header_footer$header[[p]] %||% "none"
      if (identical(w, "none") || (folio_only && !identical(w, "page"))) "" else hf_content(w)
    }, character(1))
    if (!bleed) {
      return(paste0(
        "\\fancyhead[L]{{\\setlength{\\fboxsep}{0pt}%\n",
        "  \\colorbox{", hfill, "}{%\n",
        "    \\parbox[c][", bandh, "pt][c]{\\headwidth}{%\n",
        "      \\hspace*{0.6em}%\n",
        "      {\\color{", hcol, "}\\ddlabelfont\\small\\renewcommand{\\\\}{ }%\n",
        "       ", cont[["left"]], "\\hfill ", cont[["center"]], "\\hfill ", cont[["right"]], "}%\n",
        "      \\hspace*{0.6em}}}}}"))
    }
    inset <- "\\dimexpr\\oddsidemargin+1in\\relax"
    # \\fboxsep 0: the parbox height supplies the padding, so the band is a
    # predictable height rather than colorbox's default 3pt inset plus content.
    #
    # The band is a SINGLE-LINE object. \\theauthor legitimately carries a
    # \\\\ (name over affiliation), which broke out of the fixed-height box and
    # spilled the affiliation onto the page below the band. Collapsing \\\\ to
    # a space inside the group keeps any slot content on one line whatever a
    # document puts in it.
    paste0(
      "\\fancyhead[L]{{\\setlength{\\fboxsep}{0pt}%\n",
      "  \\hspace*{-", inset, "}%\n",
      "  \\colorbox{", hfill, "}{%\n",
      "    \\parbox[c][", bandh, "pt][c]{\\paperwidth}{%\n",
      "      \\hspace*{", inset, "}%\n",
      "      {\\color{", hcol, "}\\ddlabelfont\\small\\renewcommand{\\\\}{ }%\n",
      "       ", cont[["left"]], "\\hfill ", cont[["center"]], "\\hfill ", cont[["right"]], "}%\n",
      "      \\hspace*{", inset, "}}}}}")
  }
  # A filled band supplies its own edge; a rule under it reads as an error.
  hrule_w <- if (is.null(hfill) && isTRUE(s$header_footer$header$rule)) "0.4pt" else "0pt"
  frule_w <- if (isTRUE(s$header_footer$footer$rule)) "0.4pt" else "0pt"
  for (cmd in build_hf()) add(cmd)
  add("\\renewcommand{\\headrulewidth}{", hrule_w, "}")
  add("\\renewcommand{\\footrulewidth}{", frule_w, "}")
  # article's \maketitle forces \thispagestyle{plain} on the opening page, so
  # page 1 is governed by redefining the plain style:
  #   plain  -- fancyhdr's plain: a centered folio at the foot, nothing else.
  #   none   -- nothing at all on page 1.
  #   header -- the full running head and foot, band included.
  #   folio  -- the band and the folio slots only, no running title.
  # A rule is drawn on page 1 only under header, where the head is complete.
  fp <- s$header_footer$first_page %||% "plain"
  if (identical(fp, "none")) {
    add("\\fancypagestyle{plain}{\\fancyhf{}",
        "\\renewcommand{\\headrulewidth}{0pt}\\renewcommand{\\footrulewidth}{0pt}}")
  } else if (fp %in% c("header", "folio")) {
    add("\\fancypagestyle{plain}{\\fancyhf{}", paste(build_hf(fp == "folio"), collapse = ""),
        "\\renewcommand{\\headrulewidth}{", if (fp == "header") hrule_w else "0pt", "}",
        "\\renewcommand{\\footrulewidth}{", if (fp == "header") frule_w else "0pt", "}}")
  }
  # The standalone title page (title.layout: page) is clean: no running head,
  # no masthead band, no footer and no folio. The body restarts at page 1.
  add("\\fancypagestyle{ddtitlepage}{\\fancyhf{}",
      "\\renewcommand{\\headrulewidth}{0pt}\\renewcommand{\\footrulewidth}{0pt}}")
  paste(unlist(L), collapse = "\n")
}

# page.margin is a 3-step scale (0.75/1/1.35in), but real page designs are
# asymmetric: a wider head than foot, wider sides than top. page.margins.*
# (inches) overrides it per side; any side left unset falls back to the
# page.margin shorthand, so a style can adjust one edge without restating all
# four. geometry's inner/outer are binding edges only under twoside; otherwise
# they are plainly left/right, which is how they're mapped here.
dd_geometry_opts <- function(s) {
  shorthand <- dd_len("margin", s$page$margin, "normal")
  mg <- s$page$margins
  inch <- function(x) if (is.null(x)) NULL else paste0(x, "in")
  top <- inch(mg$top); bottom <- inch(mg$bottom)
  inner <- inch(mg$inner); outer <- inch(mg$outer)

  # Margin notes (markup.*) are set in a box as wide as the outer margin
  # allows, less the gap that holds the line numbers.
  outer_in <- as.numeric(sub("in$", "", outer %||% shorthand))
  notes <- dd_markup_geometry(s, outer_in)

  if (is.null(top) && is.null(bottom) && is.null(inner) && is.null(outer)) {
    return(c(paste0("margin=", shorthand), notes))
  }

  top <- top %||% shorthand; bottom <- bottom %||% shorthand
  inner <- inner %||% shorthand; outer <- outer %||% shorthand
  twoside <- isTRUE(s$page$twoside)
  c(paste0("top=", top), paste0("bottom=", bottom),
    if (twoside) c(paste0("inner=", inner), paste0("outer=", outer))
    else c(paste0("left=", inner), paste0("right=", outer)),
    if (twoside) "twoside", notes)
}

dd_geometry <- function(s) {
  args <- as.vector(rbind("-V", paste0("geometry:", dd_geometry_opts(s))))
  # geometry's twoside mirrors the margins, but only the class option makes
  # LaTeX alternate the running heads to match.
  if (isTRUE(s$page$twoside)) args <- c(args, "-V", "classoption=twoside")
  args
}

# The title layout for a render: the pdf_document() argument wins, then the style's
# title.layout. The retired title.page_break_after still means "page", and the
# pre-port archetype names (plain, essay, journal, report) and the retired
# masthead mean "header", so an unmigrated user style renders as it did before
# rather than failing.
dd_title_layout <- function(s, override = NULL) {
  if (!is.null(override)) {
    if (!override %in% c("header", "page", "thesis")) {
      stop("title_layout must be \"header\", \"page\" or \"thesis\".", call. = FALSE)
    }
    return(override)
  }
  lay <- s$title$layout %||% "header"
  if (isTRUE(s$title$page_break_after)) lay <- "page"
  if (lay %in% c("plain", "essay", "journal", "report", "masthead")) lay <- "header"
  lay
}

#' Designed PDF output format
#'
#' `pdf_document()` renders an R Markdown document to PDF in a docdesigner
#' style. Name it in the document's YAML:
#'
#' ```yaml
#' output:
#'   docdesigner::pdf_document:
#'     style: compact
#' ```
#'
#' @param ... Passed to [rmarkdown::pdf_document()].
#' @param style A style from [designer_styles()] or a style directory path.
#' @param doublespace If `TRUE`, double-space the body text, as for a
#'   manuscript under review. Titles, headings, tables, captions, footnotes
#'   and code stay single-spaced. Overrides the style's
#'   `typography.line_height` for body text only.
#' @param title_layout `"header"` (title block at the top of the first page),
#'   `"page"` (title and abstract on a page of their own) or `"thesis"` (a
#'   thesis title page and front matter). `NULL`, the default, uses the
#'   style's `title.layout` token.
#' @param markup A named list overriding the style's `markup.*` tokens for
#'   this render, e.g. `list(line_numbers = 0)` to drop line numbers from one
#'   printout. See [designer_tokens()] for the keys.
#' @param version The version printed by the `stamp` running-head slot and by
#'   `warning: auto`. `NULL` (default): the git short hash of the document's
#'   last commit, with `+` when it has uncommitted changes, when the style
#'   prints a stamp. A string: printed as is. `FALSE`: none.
#' @param changes_since For `markup.changebars`: the version to mark changes
#'   against. A git tag, branch or commit, or a path to an earlier copy of the
#'   source. `NULL` (default): the latest git tag.
#' @return An R Markdown output format.
#' @examplesIf rmarkdown::pandoc_available("3.1.8")
#' # Building the format needs pandoc but not LaTeX
#' fmt <- pdf_document(style = "modern")
#' class(fmt)
#'
#' # Rendering needs XeLaTeX
#' if (interactive() && nzchar(Sys.which("xelatex"))) {
#'   rmd <- file.path(tempdir(), "example.Rmd")
#'   writeLines(c("---", "title: An example", "output:",
#'                "  docdesigner::pdf_document:", "    style: modern",
#'                "---", "", "Some text."), rmd)
#'   rmarkdown::render(rmd)
#' }
#' @export
pdf_document <- function(..., style = "minimal", doublespace = FALSE, title_layout = NULL,
                         markup = NULL, version = NULL, changes_since = NULL) {
  if (!requireNamespace("rmarkdown", quietly = TRUE)) stop("rmarkdown is required.", call. = FALSE)
  if (!requireNamespace("yaml", quietly = TRUE)) stop("The 'yaml' package is required.", call. = FALSE)
  # The structural template is pandoc 3.8's. Pandoc 3.1.7 and older write
  # bibliographies in an earlier form that its CSLReferences environment
  # rejects, so any document with references fails to compile. Say so here,
  # rather than through a LaTeX "missing \\item" error. With no pandoc at all
  # the format still builds (render fails later with rmarkdown's own message),
  # so the format object can be made and inspected anywhere.
  if (rmarkdown::pandoc_available() && !rmarkdown::pandoc_available("3.1.8")) {
    stop("docdesigner::pdf_document() needs pandoc 3.1.8 or newer; found ",
         as.character(rmarkdown::pandoc_version()),
         ". Update RStudio, or install pandoc from https://pandoc.org/installing.html.",
         call. = FALSE)
  }
  s <- dd_apply_markup(dd_resolve_style(style), markup)
  preamble <- dd_preamble(s)
  # Double spacing is a property of the DOCUMENT (a manuscript for review),
  # not of the style, so it is an argument here rather than a token. It comes
  # after dd_preamble()'s \linespread so it wins for body text; display text
  # keeps its own leading because dd_size() resets the stretch locally, and
  # setspace itself keeps floats and footnotes single-spaced.
  if (isTRUE(doublespace)) {
    preamble <- paste(preamble, "\\usepackage{setspace}", "\\doublespacing", sep = "\n")
  }
  header <- tempfile(fileext = ".tex"); writeLines(preamble, header)
  layout <- dd_title_layout(s, title_layout)

  base <- dd_pt(s$typography$base_size)
  fontsize <- if (base >= 11.5) "12pt" else if (base >= 10.5) "11pt" else "10pt"

  # A custom template means rmarkdown no longer adds -V graphics itself, and
  # without it graphicx is never loaded and every figure fails.
  pargs <- c(dd_geometry(s),
             "-V", "graphics",
             if (identical(layout, "page")) c("-V", "dd-title-page=true"),
             if (identical(layout, "page") && identical(s$title$page$abstract, "next"))
               c("-V", "dd-abstract-next=true"),
             "-V", paste0("papersize=", s$page$papersize),
             "-V", paste0("fontsize=", fontsize),
             "-V", "colorlinks=true",
             "-V", paste0("linkcolor=", s$links$color %||% "accent"),
             "-V", paste0("urlcolor=", s$links$color %||% "accent"))

  hl <- s$code$highlight %||% "tango"
  # BOTH old spellings are deprecated: --no-highlight and --highlight-style are
  # replaced by --syntax-highlighting=<none|style>. --highlight-style is the
  # branch 11 of the 12 styles take, so fixing only the "none" case left the
  # warning on almost every render.
  #
  # The replacement arrived in pandoc 3.8, not 3.2: 3.6.3 (RStudio's bundled
  # pandoc) rejects --syntax-highlighting as an unknown option and the render
  # dies. Gate on the version that actually has it.
  if (rmarkdown::pandoc_available("3.8")) {
    pargs <- c(pargs, paste0("--syntax-highlighting=", hl))
  } else {
    pargs <- c(pargs, if (identical(hl, "none")) "--no-highlight" else c("--highlight-style", hl))
  }

  # Structured authors (name/dept/inst/...) reduced to their names, or the
  # template prints the object as "true" in the title block. Every style.
  pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "author.lua"))

  # Underlined text holding a link: soul's \ul cannot take \url or \href, and
  # LaTeX stops. The links come out of the underline. Every style.
  pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "underline.lua"))

  # Table header treatment. Pandoc gives the header row no macro to hook from
  # the preamble, so it is done on the document tree. This must be added BEFORE
  # the two-column filter, which rewrites Tables into raw LaTeX.
  thw <- s$table$header$weight
  thc <- s$table$header$case
  if (!is.null(thw) || !is.null(thc)) {
    pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "table-header.lua"))
    if (!is.null(thw)) pargs <- c(pargs, "--metadata", paste0("dd-table-header-weight=", thw))
    if (!is.null(thc)) pargs <- c(pargs, "--metadata", paste0("dd-table-header-case=", thc))
  }

  dc <- s$paragraph$drop_cap
  if (!is.null(dc$lines)) {
    pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "drop-cap.lua"),
               "--metadata", paste0("dd-dropcap-lines=", dc$lines),
               "--metadata", paste0("dd-dropcap-color=", dc$color %||% "accent"))
  }

  # Callouts: ::: {.callout} divs become the ddcallout environment that
  # dd_preamble() defines for every style.
  pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "callout.lua"))

  # Draft markup (markup.*): paragraph numbers, flags, citation keys,
  # changebars, the argument map, heading checks, running-head marks.
  pargs <- c(pargs, dd_markup_args(s))

  # Figure frames, for a style that rules or frames its figures.
  if (isTRUE(s$figure$style %in% c("ruled", "inset"))) {
    pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "figure.lua"))
  }

  cols <- if ((s$page$columns %||% 1) == 2) 2L else 1L
  if (cols == 2L) pargs <- c(pargs, "-V", "classoption=twocolumn")
  # Tables: under two columns longtable is illegal, so every table becomes a
  # spanning table* float. Under one column, longtable splits a short table
  # across a page break after a single row; tables.lua turns short, simple
  # tables into floats that stay whole and leaves long ones as longtable.
  pargs <- c(pargs, "--lua-filter", dd_pkg_file("engine", "tables.lua"),
             "--metadata", paste0("dd-columns=", cols),
             if (identical(s$markup$floats, FALSE)) c("--metadata", "dd-tables-float=false"),
             "--metadata", paste0("dd-table-style=", s$table$style %||% "booktabs"),
             if (!identical(s$table$style %||% "booktabs", "booktabs")) {
               zc <- s$table$zebra_color %||% (if (identical(s$table$style, "zebra")) "rule!15" else NULL)
               if (!is.null(zc)) c("--metadata", paste0("dd-table-zebra=", zc))
             },
             "--metadata", paste0("dd-table-rule-below=",
                                  if (identical(s$table$header$rule_below, FALSE)) "false" else "true"))

  # Thesis layout: the style's title-page defaults go in as metadata under
  # their own key, and thesis.lua merges them with the document's own fields
  # (degree, institution, committee, signatures, copyright), which win.
  if (identical(layout, "thesis")) {
    th <- s$thesis
    inst <- th$institution
    meta <- list(statement = th$statement %||% "",
                 degree = th$degree %||% "",
                 institution = if (is.null(inst)) list() else as.list(strsplit(trimws(inst), "\n")[[1]]),
                 signatures = isTRUE(th$signatures),
                 roman = identical(s$header_footer$page_number$format, "roman"))
    mfile <- tempfile(fileext = ".yaml")
    yaml::write_yaml(list(`dd-thesis-defaults` = meta), mfile)
    pargs <- c(pargs, "-V", "dd-title-thesis=true", "--metadata-file", mfile,
               "--lua-filter", dd_pkg_file("engine", "thesis.lua"))
  }

  base <- rmarkdown::pdf_document(...,
    template = dd_pkg_file("templates", "docdesigner.tex"),
    latex_engine = "xelatex",
    number_sections = isTRUE(s$headings$number_sections),
    includes = rmarkdown::includes(in_header = header),
    pandoc_args = pargs)
  # Per-render stamps (version, date, warning: auto, the changebar reference)
  # depend on the input file, which only rmarkdown's pre-processor sees.
  # changebar writes .cb and .cb2 files beside the PDF, which tinytex's
  # cleanup does not know; they go when the render cleans up.
  post <- function(metadata, input_file, output_file, clean, verbose) {
    if (isTRUE(clean)) unlink(paste0(tools::file_path_sans_ext(output_file), c(".cb", ".cb2")))
    output_file
  }
  rmarkdown::output_format(knitr = NULL, pandoc = NULL,
    pre_processor = dd_pre_processor(s, version, changes_since),
    post_processor = post,
    base_format = base)
}
