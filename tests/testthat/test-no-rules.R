# Models where some or all of the trees have no splits (#18)

# Fit a model where no tree can be split since a node needs more samples than are
# available. catboost only has this option for some types of trees.
fit_no_splits <- function(engine, formula, data, ...) {
  if (engine == "ctb") {
    res <- fit_engine(
      engine,
      formula,
      data = data,
      grow_policy = "Depthwise",
      min_data_in_leaf = nrow(data) + 1,
      ...
    )
  } else {
    res <- fit_engine(engine, formula, data = data, min_n = nrow(data), ...)
  }
  res
}

# ------------------------------------------------------------------------------
# Helper functions

test_that("names0() makes one label per rule", {
  expect_identical(names0(0), character(0))
  expect_identical(names0(1), "rule_1")
  expect_identical(names0(10)[c(1, 10)], c("rule_01", "rule_10"))
  expect_snapshot(names0(-1), error = TRUE)
})

test_that("prune_no_rules() keeps only calls", {
  rules <- dplyr::tibble(
    tree = 1:5,
    rules = list(TRUE, quote(wt <= 2), NA, quote(wt > 2 & hp > 100), NULL),
    id = 1:5
  )
  res <- prune_no_rules(rules)
  expect_identical(res, rules[c(2, 4), ])

  # nothing to remove
  expect_identical(prune_no_rules(res), res)

  # everything is removed, but the columns are kept
  expect_identical(prune_no_rules(rules[c(1, 3), ]), rules[0, ])
  expect_identical(prune_no_rules(rules[0, ]), rules[0, ])
})

test_that("make_rule_matrix() without rules has only the predictors", {
  dat <- mtcars[, c("wt", "hp")]
  rules <- dplyr::tibble(rules = list(), label = character(0))
  res <- make_rule_matrix(dat, rules, dat[0, ])
  expect_identical(colnames(res), c("wt", "hp"))
  expect_equal(res, as.matrix(dat))

  one_row <- make_rule_matrix(dat[1, ], rules, dat[0, ])
  expect_identical(dim(one_row), c(1L, 2L))
})

test_that("extract_lgb_rules() gives the same columns with and without splits", {
  skip_if_no_engine("lgb")
  fit_lgb <- function(min_n) {
    bonsai::train_lightgbm(
      x = mtcars[, -1],
      y = mtcars$mpg,
      num_iterations = 2,
      min_data_in_leaf = min_n,
      quiet = TRUE,
      counts = FALSE
    )
  }
  none <- extract_lgb_rules(fit_lgb(nrow(mtcars)), data = mtcars)
  some <- extract_lgb_rules(fit_lgb(5), data = mtcars)
  expect_identical(nrow(none), 0L)
  expect_gt(nrow(some), 0L)
  expect_identical(none[0, ], some[0, ])
})

# ------------------------------------------------------------------------------
# No tree has a split

test_that("models without rules use only the predictors", {
  for (engine in engines) {
    set.seed(4418)
    mod <- fit_no_splits(engine, mpg ~ ., data = mtcars)
    expect_s3_class(mod, c(paste0("rule_ensemble_", engine), "rule_ensemble"))
    expect_identical(nrow(mod$rules), 0L)
    expect_named(mod$rules, c("tree", "rules", "id", "label"))
    expect_type(mod$rules$label, "character")
    expect_identical(mod$training$rows, nrow(mtcars))
    expect_setequal(
      names(glmnet_coefs(mod)),
      c("(Intercept)", names(mtcars)[-1])
    )
  }
})

test_that("models without rules are the same for each engine", {
  # The glmnet model has the same data no matter which engine was used
  coefs <- list()
  for (engine in engines) {
    set.seed(4418)
    mod <- fit_no_splits(engine, mpg ~ ., data = mtcars)
    coefs[[engine]] <- glmnet_coefs(mod)
  }
  expect_equal(coefs$ctb, coefs$xgb)
  expect_equal(coefs$lgb, coefs$xgb)
})

test_that("models without rules for classification", {
  two_class <- two_class_data()
  hpc <- hpc_subset()
  for (engine in engines) {
    set.seed(7350)
    bin_mod <- fit_no_splits(engine, Class ~ ., data = two_class)
    expect_identical(nrow(bin_mod$rules), 0L)
    bin_prob <- predict(bin_mod, two_class[1:4, 1:2], type = "prob")
    expect_named(bin_prob, c(".pred_Class1", ".pred_Class2"))
    expect_equal(rowSums(bin_prob), rep(1, 4))

    set.seed(7350)
    multi_mod <- fit_no_splits(engine, class ~ ., data = hpc)
    expect_identical(nrow(multi_mod$rules), 0L)
    multi_prob <- predict(multi_mod, hpc[1:4, -6], type = "prob")
    expect_named(multi_prob, paste0(".pred_", levels(hpc$class)))
    expect_equal(rowSums(multi_prob), rep(1, 4))
  }
})

test_that("models without rules with factor predictors", {
  penguins <- penguins_complete()
  for (engine in engines) {
    set.seed(9126)
    mod <- fit_no_splits(engine, body_mass_g ~ species + sex, data = penguins)
    expect_identical(nrow(mod$rules), 0L)
    expect_named(mod$training$ptype, c("species", "sex"))
    expect_false(anyNA(predict(mod, penguins[1:3, ])$.pred))
  }
})

test_that("models without rules with case weights", {
  for (engine in engines) {
    set.seed(3681)
    mod <- fit_no_splits(
      engine,
      mpg ~ .,
      data = mtcars,
      weights = rep(1, nrow(mtcars))
    )
    expect_identical(nrow(mod$rules), 0L)
    expect_identical(mod$training$weights, "numeric")
    expect_false(anyNA(predict(mod, mtcars[1:3, ])$.pred))
  }
})

test_that("lightgbm models without rules remove rows with missing predictors", {
  dat <- mtcars
  dat$wt[2] <- NA
  set.seed(1894)
  mod <- fit_no_splits("lgb", mpg ~ ., data = dat)
  expect_identical(nrow(mod$rules), 0L)
  expect_identical(mod$training$rows, nrow(dat) - 1L)
})

test_that("methods work for models without rules", {
  new_data <- mtcars[1:3, -1]
  for (engine in engines) {
    set.seed(6207)
    mod <- fit_no_splits(engine, mpg ~ ., data = mtcars)

    pred <- predict(mod, new_data)
    expect_named(pred, ".pred")
    expect_false(anyNA(pred$.pred))
    expect_equal(predict(mod, new_data[1, ])$.pred, pred$.pred[1])

    multi <- multi_predict(mod, new_data, penalty = c(0.01, 0.1))
    expect_identical(nrow(multi), 3L)
    expect_equal(multi$.pred[[1]]$penalty, c(0.01, 0.1))

    aug <- augment(mod, new_data)
    expect_equal(aug$.pred, pred$.pred)

    expect_identical(tidy(mod, what = "rules"), mod$rules)
  }
})

test_that("print() for a model without rules", {
  set.seed(6207)
  mod <- fit_no_splits("xgb", mpg ~ ., data = mtcars)
  expect_snapshot(print(mod))
})

test_that("show_rule() for a model without rules", {
  set.seed(6207)
  mod <- fit_no_splits("xgb", mpg ~ ., data = mtcars)
  expect_snapshot(show_rule(mod, "rule_1"), error = TRUE)
})

# ------------------------------------------------------------------------------
# Only some trees have a split

test_that("trees without splits are dropped when other trees have rules", {
  skip_if_no_engine("xgb")
  # The first trees fit most of the signal; later ones cannot reach `gamma`
  set.seed(2745)
  mod <- fit_engine(
    "xgb",
    mpg ~ .,
    data = mtcars,
    learn_rate = 0.9,
    gamma = 100
  )
  expect_gt(nrow(mod$rules), 0L)
  expect_lt(length(unique(mod$rules$tree)), 5L)
  expect_all_true(vapply(mod$rules$rules, is.call, logical(1)))
  expect_false(anyDuplicated(mod$rules$label) > 0)
  expect_false(anyNA(predict(mod, mtcars[1:3, ])$.pred))
})
