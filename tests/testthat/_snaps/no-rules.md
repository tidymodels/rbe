# names0() makes one label per rule

    Code
      names0(-1)
    Condition
      Error:
      ! `num` must be a whole number larger than or equal to 0, not the number -1.

# print() for a model without rules

    Code
      print(mod)
    Message
      RuleFit Using XGBoost
      Training Set:
      i Samples: 32
      i Predictors: 10
      i Rules: 0
      Arguments:
      * trees: 5
      * mtry: 1
      * learn_rate: 0.01
      * tree_depth: 4
      * min_n: 32
      * penalty: 0.001
      * mixture: 1
      * verbose: FALSE
      * counts: FALSE

# show_rule() for a model without rules

    Code
      show_rule(mod, "rule_1")
    Condition
      Error in `show_rule()`:
      ! A rule with id "rule_1" could not be found.

