make_rule_matrix <- function(dat, rules, ptype) {
  binary <- purrr::map(rules$rules, ~ as.numeric(rlang::eval_tidy(.x, dat)))
  # Also covers a single row of data and models where no rules were retained
  binary <- matrix(
    as.numeric(unlist(binary)),
    nrow = nrow(dat),
    ncol = length(binary)
  )

  colnames(binary) <- rules$label
  pred_mat <- model_matrix_sep(dat, ptype)

  pred_mat <- cbind(pred_mat, binary)
  pred_mat
}

prune_no_rules <- function(x) {
  # When there is no catboost split, it returns a logical of `TRUE` instead of
  # a call; we weed those out before making features or pruning
  no_rule <- purrr::map_lgl(
    x$rules,
    ~ identical(.x, TRUE) | !inherits(.x, "call")
  )
  x[!no_rule, ]
}

# `rows` are the rows used to find columns to remove; all rows are returned
prune_rules <- function(x, rows = seq_len(nrow(x))) {
  x_rows <- x[rows, , drop = FALSE]
  is_zv <- apply(x_rows, 2, function(x) vctrs::vec_unique_count(x) == 1L)
  x <- x[, !is_zv, drop = FALSE]
  x_rows <- x_rows[, !is_zv, drop = FALSE]
  lc_cols <- iter_lc_rm(x_rows)
  x <- x[, !colnames(x) %in% lc_cols, drop = FALSE]
  x
}

# Convert new data to the matrix used by the glmnet model
predictor_matrix <- function(object, new_data) {
  predictors <- hardhat::forge(new_data, object$blueprint)$predictors
  make_rule_matrix(predictors, object$rules, object$training$ptype)
}

#' Show a Specific Rule
#'
#' `show_rule()` prints the logical expression that defines one rule of a
#' fitted model. The rule identifiers are in the `label` column of the `rules`
#' element of the model (see [rule_ensemble-object]).
#' @param x An object with class `"rule_ensemble"`.
#' @param id A single character value for the rule identifier (e.g. `"rule_01"`).
#' @return The rule expression, invisibly.
#' @examples
#' if (rlang::is_installed("xgboost")) {
#'   set.seed(1)
#'   fit <- rule_ensemble(mpg ~ ., data = mtcars, trees = 5)
#'   show_rule(fit, fit$rules$label[1])
#' }
#' @export
show_rule <- function(x, id) {
  if (!inherits(x, "rule_ensemble")) {
    cli::cli_abort(
      c(
        "{.fn show_rules} is not defined for {.obj_type_friendly {x}}.",
        i = "{.arg x} should be an object with class {.cls rule_ensemble}."
      )
    )
  }
  if (length(id) > 1) {
    cli::cli_abort("{.arg id} should have a single character value.")
  }
  rlang::check_string(id, allow_empty = FALSE)
  which_id <- x$rules$label == id
  if (!any(which_id)) {
    cli::cli_abort("A rule with id {.val {id}} could not be found.")
  }
  res <- x$rules$rules[[which(which_id)]]
  cli::cli_inform("Rule: {.val {id}}")
  chr <- rlang::expr_deparse(res) |> paste(collapse = "")

  cli::cli_text("{chr}")
  invisible(res)
}
