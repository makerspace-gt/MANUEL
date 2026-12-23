# Means over the measured runs of the ollama-bench CSV files of one run, as in the tables of
# docs/benchmarks.md. Generation and prompt in tokens per second, first token and total time in seconds.
# With samples.csv and run.log of the same run, also the peak of VRAM, GTT and temperature while each
# line "messe ..." of run.log was measured. Memory counts above the lowest value of the whole run, which
# is the load with no model.
#
#   toolbox run -c manuel-r Rscript eval/bench_summary.R eval/results/2026-12-23-gufo-qwen4

dir <- commandArgs(trailingOnly = TRUE)[1]
gib <- 1024^3

files <- list.files(dir, pattern = "-p[0-9]+\\.csv$", full.names = TRUE)
speed <- do.call(rbind, lapply(files, function(f) {
  d <- read.csv(f, comment.char = "#")
  m <- function(step, col) mean(d[d$STEP == step, col])
  data.frame(file = basename(f), runs = sum(d$STEP == "generate"),
             generate = round(m("generate", "TOKEN_PER_SEC"), 1),
             prompt = round(m("prefill", "TOKEN_PER_SEC")),
             first_token_s = round(m("ttft", "NS_PER_COUNT") / 1e9, 1),
             total_s = round(m("total", "NS_PER_COUNT") / 1e9, 1))
}))
print(speed, row.names = FALSE)

samples_file <- file.path(dir, "samples.csv")
log_file <- file.path(dir, "run.log")
if (file.exists(samples_file) && file.exists(log_file)) {
  s <- read.csv(samples_file)
  log <- grep("^\\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d:\\d\\d ", readLines(log_file), value = TRUE)
  # run.log is written in the local time of MANUEL, samples.csv in seconds since 1970
  at <- as.numeric(as.POSIXct(substr(log, 1, 19), tz = "Europe/Berlin"))
  text <- substring(log, 21)
  base_vram <- min(s$vram_used)
  base_gtt <- min(s$gtt_used)
  peaks <- do.call(rbind, lapply(which(startsWith(text, "messe ")), function(i) {
    end <- if (i < length(at)) at[i + 1] else max(s$time) + 1
    w <- s[s$time >= at[i] & s$time < end, ]
    data.frame(measured = sub("^messe ", "", text[i]), samples = nrow(w),
               vram_gib = round((max(w$vram_used) - base_vram) / gib, 1),
               gtt_gib = round((max(w$gtt_used) - base_gtt) / gib, 1),
               max_temp_c = round(max(w$temp_mc) / 1000))
  }))
  cat(sprintf("\nlowest VRAM %.1f GiB, lowest GTT %.1f GiB\n", base_vram / gib, base_gtt / gib))
  print(peaks, row.names = FALSE)
}
