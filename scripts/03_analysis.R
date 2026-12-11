# =============================================================
# 03_analysis.R
# Purpose: Visualizations + decision tree model
# Input:   data/clean/licenses_clean.rds
# Run AFTER 02_clean_data.R
# =============================================================

library(dplyr)
library(readr)
library(ggplot2)
library(rpart)
library(rpart.plot)

licenses <- read_rds("data/clean/licenses_clean.rds")

nrow(licenses)

#=========================================
# Vizualization 1. Distribution if approval times (capped at 120 days to see the shape)
#=========================================

viz1 <- licenses |>
  filter(days_to_approve <=120) |>
  ggplot(aes(x = days_to_approve)) +
  geom_histogram(binwidth = 5, boundary = 0, fill = "steelblue", color = "white") +
  geom_vline(xintercept = 15, linetype = "dashed", color = "red") +
  annotate("text", x = 17, y = Inf, label = "City target: 15 days",
           hjust = 0, vjust = 2, color = "red") +
  labs(title = "Most licenses are approved quickly, but many wait much longer",
       subtitle = "New business licenses approved 2023-2025 (shown up to 120 days)",
       x = "Days from complete application to approval",
       y = "Number of licenses") +
  theme_minimal()

viz1

#========================================
# Vizualization 2. Share approval within 15 days, by license type
#========================================

viz2 <- licenses |>
  group_by(license_type) |>
  summarise(n = n(), quick_rate = mean(quick_approval)) |>
  mutate(label = paste0(license_type, " (n=", n, ")")) |>
  ggplot(aes(x = reorder(label, quick_rate), y = quick_rate)) +
  geom_col(fill = "steelblue") +
  geom_text(aes(label = scales::percent(quick_rate, accuracy = 1)),
            hjust = -0.1, size = 3.5) +
  geom_hline(yintercept = mean(licenses$quick_approval),
             linetype = "dashed", color = "gray40") +
  coord_flip() +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1.1)) +
  labs(title = "Approval speed depends heavily on license type",
       subtitle = "Share of licenses approved within 15 days (dashed line = citywide average)",
       x = NULL,
       y = "Approved within 15 days") +
  theme_minimal()

viz2

  
#========================================
# Vizualization 3. Quick approval rate by neighbourhood income, split by
#                  "slow" license types (food, tobacco, consumption) vs all others
#========================================

slow_types <- c("Retail Food Establishment", "Tobacco",
                "Consumption on Premises - Incidental Activity")

viz3_data <- licenses |>
  filter(!is.na(income_group)) |>
  mutate(type_group = if_else(license_type %in% slow_types,
                              "Food, tobacco & consumption licenses",
                              "All other licenses")) |>
  group_by(income_group, type_group) |>
  summarise(n = n(), quick_rate = mean(quick_approval), .groups = "drop")

viz3_data

viz3 <- ggplot(viz3_data, aes(x = income_group, y = quick_rate, fill = type_group)) +
  geom_col(position = "dodge") +
  geom_text(aes(label = paste0(scales::percent(quick_rate, accuracy = 1),
                               "\n(n=", n, ")")),
            position = position_dodge(width = 0.9), vjust = -0.3, size = 3.2) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1.1)) +
  scale_fill_manual(values = c("steelblue", "darkorange")) +
  labs(title = "Do businesses in lower-income neighborhoods wait longer?",
       subtitle = "Share approved within 15 days, by ZIP code median household income",
       x = "Neighborhood (ZIP code) median household income",
       y = "Approved within 15 days",
       fill = NULL) +
  theme_minimal() +
  theme(legend.position = "top")

viz3
  
# ======================================
# Save charts
# ======================================
dir.create("reports/figures", recursive = TRUE, showWarnings = FALSE)
ggsave("reports/figures/viz1_approval_times.png", viz1, width = 8, height = 5)
ggsave("reports/figures/viz2_license_type.png",   viz2, width = 9, height = 5)
ggsave("reports/figures/viz3_income_equity.png",  viz3, width = 9, height = 5)
  
#======================================
# Step 5. Decision tree
# Part 6. Prepare the data and split 80/20
#======================================

model_data <- licenses |>
  mutate(
    quick_approval        = factor(quick_approval, levels = c(0, 1)),
    community_area_name   = factor(community_area_name),
    conditional_approval  = factor(conditional_approval)
  ) |>
  select(quick_approval,
         community_area_name, income_group,
         license_type, n_activities, conditional_approval, start_month)
  
# Leakage check: no approval date, issue date, payment date,
# license status or days_to_approve in the predictions.
names(model_data)

set.seed(446)
train_index <- sample(nrow(model_data), size = round(0.8 * nrow(model_data)))
  
train <- model_data[train_index, ]
test <- model_data[-train_index, ]

nrow(train)
nrow(test)

# Check the outcome balance is similar in both sets
prop.table(table(train$quick_approval))
prop.table(table(test$quick_approval))

#========================================
# Part 7. Train two decision trees
#========================================

# Limits on tree growth to avoid overfitting
tree_control <- rpart.control(maxdepth = 4,
                              cp = 0.001,
                              minsplit = 50)

# Model A. location only
model_a <- rpart(quick_approval ~ community_area_name + income_group,
                 data = train, method = "class", control = tree_control)

# Model B. location + application details
model_b <- rpart(quick_approval ~ community_area_name + income_group +
                 license_type + n_activities + conditional_approval + start_month,
                 data = train, method = "class", control = tree_control)

# Plot the trees
rpart.plot(model_a, extra = 104, main = "Model A: Location only")
rpart.rules(model_a)

rpart.plot(model_b, extra = 104, main = "Model B: Location + license details")

# Which variables matter most in Model B?
model_b$variable.importance

#=================================
# Part 8. Evaluate both models on TEST data
#=================================

evaluate <- function(model, data) {
  predicted <- predict(model, data, type = "class")
  cm <- table(Predicted = predicted, Actual = data$quick_approval)
  TP <- cm["1", "1"]; TN <- cm["0", "0"]
  FP <- cm["1", "0"]; FN <- cm["0", "1"]
  list(confusion_matrix = cm,
       accuracy    = round((TP + TN) / sum(cm), 3),
       sensitivity = round(TP / (TP + FN), 3),   
       specificity = round(TN / (TN + FP), 3))   
}

# Test-set results
evaluate(model_a, test)
evaluate(model_b, test)

# Training accuracy (to compare with test accuracy)
evaluate(model_a, train)$accuracy
evaluate(model_b, train)$accuracy







