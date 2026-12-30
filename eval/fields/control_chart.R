# Draws how often the values of MANUEL for device type, power source and finding were right, from the
# control table of the n8n workflow "Kontrolltabelle erzeugen", see eval/fields/control_counts.R and
# docs/adr/0091-laeufe-am-satz-aus-n8n-per-ssh-starten.adoc. One bar per field over all tickets, split into
# right, wrong (changed or removed), missing (MANUEL left it empty, the review added one) and empty, with
# precision and recall next to it. The subtitle names the tickets, events and period, the caption explains
# the values. The table holds real tickets, so the charts stay next to it and out of the repository, see ADR 2.
#
# Run in the repository root after control_counts.R, the tags are those of the node "set tags":
#   toolbox run -c manuel-r Rscript eval/fields/control_chart.R eval/results/<dir>/<table>.tsv 2024-01-06,2024-02-03

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(ggplot2)
})
source("eval/r/theme.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("Aufruf: Rscript eval/fields/control_chart.R <Kontrolltabelle.tsv> <Tags, mit Komma getrennt>")
input <- args[[1]]
base <- sub("\\.tsv$", "", input)
totals_file <- paste0(base, "_totals.tsv")
if (!file.exists(totals_file)) stop("Zuerst eval/fields/control_counts.R laufen lassen, es fehlt ", totals_file)

dates <- sort(as.Date(strsplit(args[[2]], ",")[[1]]))
if (anyNA(dates)) stop("Tags müssen Datums-Tags wie 2024-01-06 sein")
# The date after "control-" is when n8n wrote the table, the tags in front of it are dates too
stamp <- sub("^control-", "", regmatches(basename(input), regexpr("control-\\d{4}-\\d{2}-\\d{2}", basename(input))))
stamp <- if (length(stamp) == 1) format(as.Date(stamp), "%d.%m.%Y") else format(Sys.Date(), "%d.%m.%Y")

FIELDS <- c(device_type = "Art des Geräts", power_supply = "Stromversorgung", problem = "Befund")
PARTS <- c(right = "richtig", wrong = "falsch", missing = "fehlte", empty = "leer")
COLOURS <- c(right = "#2A78D6", wrong = "#EB6834", missing = "#8A5CD6", empty = light[["grid"]])

totals <- read_tsv(totals_file, col_types = cols(field = col_character(), .default = col_double())) |>
  filter(field %in% names(FIELDS)) |>
  mutate(label = factor(FIELDS[field], levels = rev(FIELDS)))
tickets <- unique(totals$tickets)
stopifnot(length(tickets) == 1)

parts <- bind_rows(
  transmute(totals, label, part = "right", n = true_positive),
  transmute(totals, label, part = "wrong", n = changed + removed),
  transmute(totals, label, part = "missing", n = added),
  transmute(totals, label, part = "empty", n = both_empty)
) |>
  mutate(part = factor(part, levels = rev(names(PARTS))))
stopifnot(all(summarise(parts, s = sum(n), .by = label)$s == tickets))
# Parts without devices would be rectangles of width 0, which asciidoctor-pdf rejects in the case study
parts <- filter(parts, n > 0)

de <- function(x) format(x, big.mark = ".", decimal.mark = ",", trim = TRUE)
pct <- function(x) ifelse(is.na(x), "–", paste0(de(round(100 * x)), " %"))
rates <- totals |>
  mutate(text = paste0("Präzision ", pct(precision), "\nTrefferquote ", pct(recall)))

events <- length(dates)
period <- if (format(dates[1], "%Y") == format(dates[events], "%Y")) {
  paste0(format(dates[1], "%d.%m."), " bis ", format(dates[events], "%d.%m.%Y"))
} else {
  paste0(format(dates[1], "%d.%m.%Y"), " bis ", format(dates[events], "%d.%m.%Y"))
}
subtitle <- paste0(de(tickets), " Geräte aus ", events, " Terminen des Repair Café vom ", period,
                   ", jedes von Hand geprüft. Stand ", stamp, ".")
caption <- paste(
  "Richtig heißt, der Wert von MANUEL blieb nach der Prüfung stehen. Falsch heißt, er wurde geändert oder gelöscht.",
  "Fehlte heißt, MANUEL hat nichts eingetragen, bei der Prüfung kam ein Wert dazu. Leer heißt, das Feld blieb bei beiden leer.",
  "Präzision ist der Anteil der Werte von MANUEL, die stimmen. Trefferquote ist der Anteil der Werte nach der Prüfung, die MANUEL schon richtig hatte.",
  "Als Wert von MANUEL zählen die KI-Agenten, die Websuche und die Vorschläge aus dem Katalog. Beim Befund zählt jede Änderung nach der KI als falsch, auch eine kleine.",
  sep = "\n")

plot <- ggplot(parts, aes(x = n, y = label, fill = part)) +
  geom_col(width = 0.62, colour = light[["bg"]], linewidth = 0.8) +
  geom_text(aes(label = ifelse(n >= 8 & part != "empty", n, "")), position = position_stack(vjust = 0.5),
            colour = "white", size = 3.6, fontface = "bold") +
  geom_text(aes(label = ifelse(n >= 8 & part == "empty", n, "")), position = position_stack(vjust = 0.5),
            colour = light[["secondary"]], size = 3.6) +
  geom_text(data = rates, aes(x = tickets, y = label, label = text), inherit.aes = FALSE,
            hjust = 0, nudge_x = tickets * 0.02, colour = light[["primary"]], size = 3.6, lineheight = 1.05) +
  scale_fill_manual(values = COLOURS, labels = PARTS, breaks = names(PARTS), drop = FALSE) +
  scale_x_continuous(limits = c(0, tickets * 1.28), breaks = seq(0, tickets, by = if (tickets > 100) 25 else 10),
                     expand = expansion(mult = c(0, 0))) +
  labs(title = "Wie oft MANUEL richtig lag", subtitle = subtitle, caption = caption, x = "Geräte", y = NULL) +
  theme_manuel() +
  theme(panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = light[["grid"]], linewidth = 0.4),
        axis.text.y = element_text(colour = light[["primary"]], size = 11),
        plot.caption = element_text(lineheight = 1.25, margin = margin(t = 14)))

name <- paste0(basename(base), "_chart")
out <- save_chart(plot, name, width = 880, height = 500, dir = dirname(input))
png <- file.path(dirname(input), paste0(name, ".png"))
ragg::agg_png(png, width = 1760, height = 1000, res = 144, background = light[["bg"]])
print(plot)
invisible(dev.off())
cat(c(out, png), sep = "\n")
