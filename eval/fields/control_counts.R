# Counts per device type and per power source how often the AI value was right, false positive or
# false negative, from the table of the n8n workflow "Kontrolltabelle erzeugen"
# (n8n/workflows/control_table.json, docs/adr/0091-laeufe-am-satz-aus-n8n-per-ssh-starten.adoc).
# The table holds real tickets, so it and the results stay out of the repository, see ADR 2.
#
# For each ticket and field the last value set by the AI is compared with the current value after
# the human review. The column _by_ai holds what an AI agent, the web search (user n8n) or the catalog
# suggestions of ADR 76 (user System) wrote last, so every value set by the machine counts:
#   same value            true positive for that value
#   both set, different   false positive for the AI value, false negative for the current value
#   only a current value  false negative for the current value, the AI left the field empty
#   only an AI value      false positive for the AI value, a human removed it
#
# Writes next to the table, named after it, _counts.tsv (one row per field and value), _totals.tsv (one row
# per field), _corrections.tsv (every ticket where AI value and current value differ) and lauf.json.
#
# Run in the repository root, see docs/adr/0049-daten-mit-r-auswerten.adoc:
#   toolbox run -c manuel-r Rscript eval/fields/control_counts.R eval/results/<dir>/<table>.tsv

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tidyr)
})
source("eval/r/lauf.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1) stop("Aufruf: Rscript eval/fields/control_counts.R <Kontrolltabelle.tsv>")
input <- args[[1]]
table <- read_tsv(input, col_types = cols(.default = col_character()), na = "")

# Options of power_supply as in zammad/objects.rb
POWER <- c(adapter = "mit Netzteil", mains = "230 V", battery = "Batterie",
           rechargeable = "Akku", none = "ohne Kabel (Mechanik)")

labels <- bind_rows(
  transmute(table, field = "device_type", value = device_type, name = device_type_name),
  transmute(table, field = "device_type", value = device_type_by_ai, name = device_type_by_ai_name),
  tibble(field = "power_supply", value = names(POWER), name = unname(POWER))
) |>
  filter(!is.na(value)) |>
  distinct(field, value, .keep_all = TRUE)

pairs <- bind_rows(
  transmute(table, number, field = "device_type", ai = device_type_by_ai, now = device_type),
  transmute(table, number, field = "power_supply", ai = power_supply_by_ai, now = power_supply)
) |>
  mutate(differ = coalesce(ai != now, !(is.na(ai) & is.na(now))))

hits <- bind_rows(
  pairs |> filter(!is.na(now)) |> transmute(field, value = now, kind = "occurs"),
  pairs |> filter(!is.na(ai), !differ) |> transmute(field, value = ai, kind = "true_positive"),
  pairs |> filter(!is.na(ai), differ) |> transmute(field, value = ai, kind = "false_positive"),
  pairs |> filter(!is.na(now), differ) |> transmute(field, value = now, kind = "false_negative")
)

rates <- function(d) {
  mutate(d,
         precision = round(true_positive / (true_positive + false_positive), 2),
         recall = round(true_positive / (true_positive + false_negative), 2))
}

counts <- hits |>
  count(field, value, kind) |>
  complete(nesting(field, value), kind = c("occurs", "true_positive", "false_positive", "false_negative"),
           fill = list(n = 0)) |>
  pivot_wider(names_from = kind, values_from = n) |>
  left_join(labels, by = c("field", "value")) |>
  select(field, value, name, occurs, true_positive, false_positive, false_negative) |>
  rates() |>
  arrange(field, desc(false_positive + false_negative), desc(occurs), value)

totals <- pairs |>
  group_by(field) |>
  summarise(tickets = n(),
            both_empty = sum(is.na(ai) & is.na(now)),
            true_positive = sum(!is.na(ai) & !differ),
            changed = sum(!is.na(ai) & !is.na(now) & differ),
            added = sum(is.na(ai) & !is.na(now)),
            removed = sum(!is.na(ai) & is.na(now)),
            .groups = "drop") |>
  mutate(false_positive = changed + removed, false_negative = changed + added) |>
  rates()

name_of <- function(f, v) labels$name[match(paste(f, v), paste(labels$field, labels$value))]
corrections <- pairs |>
  filter(differ) |>
  transmute(number, field, ai, ai_name = name_of(field, ai), now, now_name = name_of(field, now)) |>
  arrange(field, now_name, number)

# Named after the table, so several tables in one directory keep their own results
outputs <- paste0(sub("\\.tsv$", "", input), c("_counts.tsv", "_totals.tsv", "_corrections.tsv"))
write_tsv(counts, outputs[[1]], na = "")
write_tsv(totals, outputs[[2]], na = "")
write_tsv(corrections, outputs[[3]], na = "")
write_run(outputs[[1]], inputs = input, outputs = outputs)

print(totals, width = Inf)
print(head(filter(counts, false_positive + false_negative > 0), 20), width = Inf)
