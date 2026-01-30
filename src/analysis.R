# ============================================================
# Crypto VAR + Granger + IRF/FEVD + DCC-GARCH
# Author: Nicky Thakurathi
# ============================================================

suppressPackageStartupMessages({
  library(data.table)
  library(vars)
  library(ggplot2)
  library(reshape2)
  library(igraph)
  library(rmgarch)
})

setDTthreads(0)

DATA_PATH <- "data/crypto.csv"
OUT_DIR   <- "outputs"
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)

# ---- Import ----
if (!file.exists(DATA_PATH)) stop("Missing file: data/crypto.csv")
ts_crypto <- fread(DATA_PATH)

# ---- Reshape long -> wide ----
crypto_wide <- data.table::dcast(ts_crypto, timestamp ~ symbol, value.var = "return")

# Force data.table no matter what dcast returned
crypto_wide <- data.table::as.data.table(crypto_wide)

crypto_wide[, timestamp := as.POSIXct(timestamp, tz = "UTC")]
data.table::setorder(crypto_wide, timestamp)
crypto_wide <- na.omit(crypto_wide)

setorder(crypto_wide, timestamp)
crypto_wide <- na.omit(crypto_wide)

keep_syms <- c("BTC", "ETH", "BNB", "XRP", "DOGE")
missing_syms <- setdiff(keep_syms, names(crypto_wide))
if (length(missing_syms) > 0) stop(paste("Missing symbols:", paste(missing_syms, collapse=", ")))

returns_dt <- crypto_wide[, ..keep_syms]

# ---- Descriptive stats ----
desc_stats <- returns_dt[, lapply(.SD, function(x) {
  c(N = sum(!is.na(x)), Mean = mean(x), SD = sd(x), Min = min(x), Max = max(x))
})]
desc_stats <- as.data.table(t(desc_stats), keep.rownames = "Asset")
fwrite(desc_stats, file.path(OUT_DIR, "descriptive_stats.csv"))

# ---- Correlation + heatmap ----
returns_df <- as.data.frame(lapply(returns_dt, as.numeric))
cor_matrix <- cor(returns_df)
write.csv(cor_matrix, file.path(OUT_DIR, "correlation_matrix.csv"), row.names = TRUE)

cor_melt <- melt(cor_matrix)
p_heat <- ggplot(cor_melt, aes(Var1, Var2, fill = value)) +
  geom_tile(color = "white", linewidth = 0.5) +
  scale_fill_gradient2(low = "#2c7bb6", mid = "white", high = "#d7191c",
                       midpoint = 0, limits = c(-1, 1), name = "Correlation") +
  coord_fixed() +
  labs(title = "Crypto Return Correlation Heatmap", x = "", y = "") +
  theme_minimal(base_size = 14) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1),
        plot.title = element_text(hjust = 0.5, face = "bold"))

ggsave(file.path(OUT_DIR, "corr_heatmap.png"), p_heat, width = 8, height = 6, dpi = 300)

# ---- Time series plot ----
plot_dt <- cbind(crypto_wide[, .(timestamp)], returns_dt)
plot_melt <- melt(plot_dt, id.vars = "timestamp", variable.name = "Asset", value.name = "Return")

p_ts <- ggplot(plot_melt, aes(timestamp, Return, color = Asset)) +
  geom_line(linewidth = 0.4, alpha = 0.9) +
  labs(title = "Time Series of Cryptocurrency Returns",
       subtitle = "Returns for BTC, ETH, BNB, XRP, DOGE",
       x = "Time", y = "Return", color = "Crypto") +
  theme_minimal(base_size = 14) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1),
        legend.position = "top",
        plot.title = element_text(hjust = 0.5, face = "bold"),
        plot.subtitle = element_text(hjust = 0.5))

ggsave(file.path(OUT_DIR, "returns_timeseries.png"), p_ts, width = 10, height = 6, dpi = 300)

# ---- VAR(1) ----
n_trim <- 55000
if (nrow(crypto_wide) > (n_trim + 10)) {
  crypto_trim <- crypto_wide[1:(.N - n_trim)]
} else {
  crypto_trim <- crypto_wide
}
var_data <- crypto_trim[, ..keep_syms]

var_mdl <- VAR(var_data, p = 1, type = "const")
capture.output(summary(var_mdl), file = file.path(OUT_DIR, "var_summary.txt"))

# ---- Granger causality ----
granger_results <- rbindlist(lapply(keep_syms, function(cause_sym) {
  g <- causality(var_mdl, cause = cause_sym)$Granger
  data.table(Cause = cause_sym,
             F_stat = as.numeric(g$statistic),
             p_value = as.numeric(g$p.value))
}))
fwrite(granger_results, file.path(OUT_DIR, "granger_results.csv"))

# ---- Granger network (p < 0.05) ----
edges <- granger_results[p_value < 0.05, .(from = Cause)]
edges <- edges[, .(to = keep_syms[keep_syms != from]), by = from]
edges[, pval := granger_results[match(from, Cause), p_value]]

g <- graph_from_data_frame(edges, vertices = keep_syms, directed = TRUE)
E(g)$width <- pmax(1, -log10(E(g)$pval) * 2)

png(file.path(OUT_DIR, "granger_network.png"), width = 900, height = 700)
plot(g, layout = layout_with_fr(g),
     vertex.color = "orange", vertex.size = 30,
     vertex.label.color = "navy", vertex.label.cex = 1.2,
     edge.arrow.size = 0.5, edge.color = "gray",
     main = "Granger Causality Network (p < 0.05)")
dev.off()

# ---- IRF example: BTC -> ETH ----
irf_obj <- irf(var_mdl, impulse = "BTC", response = "ETH", boot = TRUE)
png(file.path(OUT_DIR, "irf_btc_to_eth.png"), width = 900, height = 650)
plot(irf_obj)
dev.off()

# ---- FEVD ----
fevd_obj <- fevd(var_mdl)
png(file.path(OUT_DIR, "fevd.png"), width = 900, height = 650)
plot(fevd_obj)
dev.off()

# ---- Forecast (1-step) ----
fcst <- predict(var_mdl, n.ahead = 1)
capture.output(fcst, file = file.path(OUT_DIR, "var_forecast.txt"))

# ---- DCC-GARCH(1,1) ----
uspec <- ugarchspec(
  variance.model = list(model = "sGARCH", garchOrder = c(1,1)),
  mean.model = list(armaOrder = c(0,0), include.mean = TRUE),
  distribution.model = "norm"
)

mspec <- multispec(replicate(length(keep_syms), uspec))
dccspec_obj <- dccspec(uspec = mspec, dccOrder = c(1,1), distribution = "mvnorm")
dcc_fit <- dccfit(dccspec_obj, data = var_data)

# Example correlation series: BTC vs ETH (by name, not order)
rc <- rcor(dcc_fit)
btc_i <- which(keep_syms == "BTC")
eth_i <- which(keep_syms == "ETH")
corr_btc_eth <- as.double(rc[btc_i, eth_i, ])

corr_dt <- data.table(timestamp = crypto_trim$timestamp,
                      corr_btc_eth = corr_btc_eth)

fwrite(corr_dt, file.path(OUT_DIR, "dcc_corr_btc_eth.csv"))

p_corr <- ggplot(corr_dt, aes(timestamp, corr_btc_eth)) +
  geom_line(color = "red", linewidth = 0.3) +
  labs(title = "DCC-GARCH Dynamic Correlation (BTC vs ETH)",
       x = NULL, y = "Correlation") +
  theme_minimal(base_size = 14)

ggsave(file.path(OUT_DIR, "dcc_corr_btc_eth.png"), p_corr, width = 10, height = 4, dpi = 300)

dcc_fcst <- dccforecast(dcc_fit, n.ahead = 1)
capture.output(dcc_fcst, file = file.path(OUT_DIR, "dcc_forecast.txt"))

# ---- Save session info ----
capture.output(sessionInfo(), file = file.path(OUT_DIR, "sessionInfo.txt"))

message("Done. Check outputs/ for results.")
