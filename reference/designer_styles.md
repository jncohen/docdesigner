# List available docdesigner styles

Prints each style under its set, with its description wrapped to the
console width. The value is an ordinary data frame (columns `style`,
`label`, `description`, `set`);
[`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html) drops the
printing.

## Usage

``` r
designer_styles()
```

## Value

A data frame of styles with the set they come from, classed `dd_styles`
for printing.
