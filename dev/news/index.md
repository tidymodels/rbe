# Changelog

## rbe (development version)

- Fixed a bug ([\#18](https://github.com/tidymodels/rbe/issues/18))
  where a tree produces no splits and an invalid rule was made. When
  none of the trees have splits, the model is now fit using only the
  original predictors.

## rbe 0.1.0

CRAN release: 2026-12-23

- Initial CRAN submission.
