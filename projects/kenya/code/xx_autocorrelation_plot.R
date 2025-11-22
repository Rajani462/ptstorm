library(data.table)
library(ggplot2)

# df_jan <- fread("C:/Users/rkpra/OneDrive/Documents/R_projects/ptstorm/projects/examples/data/imerg_kenya_rainyhours_jan.csv")
# setnames(df_jan, "precip", "precip_30min")

df_jan <- readRDS("./projects/examples/data/kenya_imerg_200101_30min.rds")
# --- Select one grid cell ---
lat0 <- -4.95
lon0 <- 34.05

sub <- df_jan[lat == lat0 & lon == lon0]
tol <- 1e-5
sub <- df_jan[abs(lat - lat0) < tol & abs(lon - lon0) < tol]

# Extract precipitation series (storm-only or full series)
x <- sub$precip_30min  # <- change to sub$precip if needed

# ---------------- Marra decorrelation calculation -----------------

decorrelation_time <- function(data, max_sep = 480, q = 0.75) {
  
  ac <- acf(data, lag.max = max_sep, plot = FALSE)$acf
  ACF <- as.numeric(ac)
  
  # Build triangle matrix for quantile noise level
  M <- matrix(rep(ACF, max_sep + 1),
              nrow = length(ACF),
              ncol = max_sep + 1)
  M[upper.tri(M)] <- NA
  
  qvals <- apply(M, 2, function(col)
    quantile(col, probs = q, na.rm = TRUE))
  
  comp <- ACF[1:length(qvals)] < qvals
  decor <- which(comp)[1]
  if (is.na(decor)) decor <- 240
  
  list(ACF = ACF, qvals = qvals, decor = decor - 1)
}

res <- decorrelation_time(x)

ACF  <- res$ACF
qval <- res$qvals
rp   <- res$decor    # running parameter (in lags)

# Lag in *hours* (each lag = 30 min)
lag_hours <- (0:(length(ACF)-1)) * 0.5

# ---------------- Make plotting data -----------------
plot_dt <- data.table(
  lag = lag_hours,
  ACF = ACF,
  noise = qval
)

# ---------------- Plot -----------------
ggplot(plot_dt, aes(lag, ACF)) +
  geom_point(color = "blue", alpha = 0.7, size = 2) +
  geom_line(aes(y = noise), linetype = "dashed", size = 1) +
  geom_vline(xintercept = rp * 0.5, color = "red", size = 1) + 
  #coord_cartesian(xlim = c(0, 50)) +   # <--- LIMIT X AXIS
  #scale_y_log10() +
  labs(
    title = sprintf("Running Parameter for lat=%.2f, lon=%.2f", lat0, lon0),
    x = "Time lag [hours]",
    y = "Temporal autocorrelation R"
  ) +
  theme_bw(base_size = 14)


ggplot(plot_dt, aes(lag, ACF)) +
  geom_point(color = "blue", alpha = 0.7, size = 2) +
  geom_line(aes(y = noise), linetype = "dashed", size = 1) +
  geom_vline(xintercept = rp * 0.5, color = "red", size = 1) +
  #coord_cartesian(xlim = c(0, 50)) +
  scale_y_log10(
    breaks = 10^seq(-3, 0, by = 1),           # 10^0, 10^-1, 10^-2, 10^-3
    labels = scales::trans_format("log10", scales::math_format(10^.x))
  ) +
  labs(
    title = sprintf("Running Parameter for lat=%.2f, lon=%.2f", lat0, lon0),
    x = "Time lag [hours]",
    y = "Temporal autocorrelation R"
  ) +
  theme_bw(base_size = 14)

ggplot(plot_dt, aes(lag, ACF)) +
  geom_point(color = "blue", alpha = 0.7, size = 2) +
  geom_line(aes(y = noise), linetype = "dashed", size = 1) +   # Marra threshold
  geom_hline(yintercept = qval[1], linetype = "dotted", color = "black") +  # horizontal line
  geom_vline(xintercept = rp * 0.5, color = "red", size = 1) + 
  labs(
    title = sprintf("Running Parameter for lat=%.2f, lon=%.2f", lat0, lon0),
    x = "Time lag [hours]",
    y = "Temporal autocorrelation R"
  ) +
  theme_bw(base_size = 14)

###################################################


# ---------------- Exponential decay fit to ACF -----------------

# We only fit the portion where ACF is positive and decreasing
valid <- which(ACF > 0)
ac_lag  <- lag_hours[valid]
ac_vals <- ACF[valid]

# Exponential model: ACF(t) = exp(-t / tau)
exp_model <- nls(
  ac_vals ~ exp(-ac_lag / tau),
  start = list(tau = 5),   # starting guess in hours
  control = list(maxiter = 100, warnOnly = TRUE)
)

tau <- coef(exp_model)[["tau"]]

# Independent event definition: ACF = 1/e
independent_time <- tau   # since exp(-1) occurs at t = tau

cat("Exponential decay timescale tau =", tau, "hours\n")
cat("Independent event duration =", independent_time, "hours\n")

# Exponential fitted curve
fit_curve <- data.table(
  lag = ac_lag,
  ACF_fit = exp(-ac_lag / tau)
)

# ---------------- Plot exponential fit -----------------
ggplot() +
  geom_point(data = plot_dt, aes(lag, ACF), color = "blue", alpha = 0.7, size = 2) +
  geom_line(data = fit_curve, aes(lag, ACF_fit), color = "red", size = 1.2) +
  geom_hline(yintercept = exp(-1), linetype = "dashed", color = "black") +
  geom_vline(xintercept = independent_time, linetype = "dotted", color = "black") +
  #coord_cartesian(xlim = c(0, 50)) +
  labs(
    title = sprintf("Exponential Fit for lat=%.2f, lon=%.2f", lat0, lon0),
    x = "Time lag [hours]",
    y = "Temporal autocorrelation R"
  ) +
  theme_bw(base_size = 14)

