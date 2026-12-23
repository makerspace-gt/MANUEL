# Speed of the candidates for the language model in Ollama and Gufo, measured on one day by
# eval/results/2026-12-23-alle/run.sh. Two panels with their own axis: generation in tokens per
# second and total time for 200 tokens answer, both for a prompt of 4096 tokens. Colour is the engine.
#
# Run in the repository root, see docs/adr/0049-daten-mit-r-auswerten.adoc:
#   toolbox run -c manuel-r Rscript eval/engines_chart.R

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
})
source("eval/r/theme.R")

dir <- "eval/results/2026-12-23-alle"
tokens <- 4096
runs <- tribble(
  ~file, ~label, ~engine,
  "ollama-qwen3-6-35b-a3b", "qwen3.6 35B-A3B", "Ollama",
  "ollama-qwen3-8-27b", "qwen3.8 27B", "Ollama",
  "ollama-qwen4-35b-a3b", "qwen4 35B-A3B", "Ollama",
  "gufo-off", "qwen4 35B-A3B ohne Vorhersage", "Gufo",
  "gufo-dflash2", "qwen4 35B-A3B mit DFlash2", "Gufo"
)

means <- pmap(runs, \(file, label, engine) {
  d <- read.csv(file.path(dir, sprintf("%s-p%d.csv", file, tokens)), comment.char = "#")
  tibble(label, engine,
         generate = mean(d$TOKEN_PER_SEC[d$STEP == "generate"]),
         total = mean(d$NS_PER_COUNT[d$STEP == "total"]) / 1e9)
}) |> bind_rows()

de <- function(x, digits = 1) formatC(x, format = "f", digits = digits, decimal.mark = ",")
panels <- c(generate = "Generierung in Token/s, mehr ist besser",
            total = "Gesamtzeit in Sekunden, weniger ist besser")
long <- bind_rows(
  transmute(means, label, engine, panel = panels[["generate"]], value = generate),
  transmute(means, label, engine, panel = panels[["total"]], value = total)
) |>
  mutate(label = factor(label, levels = rev(runs$label)),
         panel = factor(panel, levels = panels),
         engine = factor(engine, levels = c("Ollama", "Gufo")))

plot <- ggplot(long, aes(value, label, fill = engine)) +
  geom_col(width = 0.62) +
  geom_text(aes(label = de(value)), hjust = -0.15, size = 3.6, colour = light[["primary"]]) +
  facet_wrap(vars(panel), scales = "free_x") +
  scale_fill_manual(values = c(Ollama = light[["s1"]], Gufo = light[["s2"]])) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.18))) +
  labs(title = "Sprachmodelle auf MANUEL in Ollama und Gufo",
       subtitle = sprintf("Prompt mit %d Tokens, Antwort mit 200 Tokens, Mittel aus 5 Läufen, gemessen am 23.12.2026",
                          tokens),
       x = NULL, y = NULL,
       caption = paste("Radeon 890M mit 32 GiB UMA. Ollama 0.40.21 mit Q4_K_M, Gufo 0.44.0 mit UD-Q4_K_XL.",
                       "Rohdaten in eval/results/2026-12-23-alle")) +
  theme_manuel() +
  theme(panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = light[["grid"]], linewidth = 0.4),
        axis.line.x = element_blank(),
        axis.text.y = element_text(colour = light[["primary"]]))

print(as.data.frame(means), row.names = FALSE)
save_chart(plot, "engines-vergleich", width = 880, height = 400)
