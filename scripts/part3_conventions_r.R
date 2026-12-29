# Part 3: metadata conventions in practice (R)
# Time encoding, packed data, fill values, and quality flags.
# Run from the scripts folder: Rscript part3_conventions_r.R
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
DATA <- if (length(script)) file.path(dirname(normalizePath(script)), "..", "data") else file.path("..", "data")

# Decode a CF time coordinate of the form "<unit> since <date> <time>".
cf_time <- function(values, units) {
  parts <- strsplit(units, " since ")[[1]]
  origin <- as.POSIXct(sub("T", " ", sub("Z$| UTC$", "", parts[2])), tz = "UTC")
  secs <- switch(parts[1], seconds = 1, minutes = 60, hours = 3600, days = 86400)
  origin + values * secs
}

# --- Time encoding: OISST stores time as "days since 1978-01-01 12:00:00".
nc <- nc_open(file.path(DATA, "oisst_20260601.nc"))
units <- ncatt_get(nc, "time", "units")$value
tv <- ncvar_get(nc, "time")
cat("OISST time\n")
cat("  units:", units, "\n")
cat("  stored value:", tv, "\n")
cat("  decoded:", format(cf_time(tv, units), "%Y-%m-%d %H:%M:%S"), "\n")

# --- Packed data: sst is stored as 16-bit integers.
# ncdf4 applies scale_factor and add_offset by default.
lat <- ncvar_get(nc, "lat")
lon <- ncvar_get(nc, "lon")
i <- which.min(abs(lat - 35.125))   # R indices start at 1
j <- which.min(abs(lon - 285.125))
sst <- ncvar_get(nc, "sst", collapse_degen = FALSE)  # lon, lat, zlev, time
raw <- ncvar_get(nc, "sst", collapse_degen = FALSE, raw_datavals = TRUE)
scale <- ncatt_get(nc, "sst", "scale_factor")$value
offset <- ncatt_get(nc, "sst", "add_offset")$value
cat("OISST sst at", lat[i], "N,", lon[j], "E\n")
cat("  raw stored value:", raw[j, i, 1, 1], "\n")
cat(sprintf("  unpacked = raw * %.2f + %.2f = %.2f\n", scale, offset, raw[j, i, 1, 1] * scale + offset))
cat(sprintf("  value returned with automatic unpacking: %.2f\n", sst[j, i, 1, 1]))
fill <- ncatt_get(nc, "sst", "_FillValue")$value
cat("  cells equal to the fill value -999:", sum(raw[, , 1, 1] == fill), "of", length(raw), "\n")
cat("  missing cells after automatic decoding:", sum(is.na(sst)), "\n")
nc_close(nc)

# --- Fill values and flags in the Blue Hen profile.
bh <- nc_open(file.path(DATA, "bluehen_profile.nc"))
sal <- ncvar_get(bh, "salinity")
cat("Blue Hen salinity\n")
cat("  _FillValue:", format(ncatt_get(bh, "salinity", "_FillValue")$value, digits = 7), "\n")
cat("  valid_min:", ncatt_get(bh, "salinity", "valid_min")$value,
    " valid_max:", ncatt_get(bh, "salinity", "valid_max")$value, "\n")
# ncdf4 turns _FillValue into NA, but does not apply valid_min and valid_max.
cat("  rows read as NA by ncdf4:", sum(is.na(sal)), "of", length(sal), "\n")
stored <- ncvar_get(bh, "salinity", raw_datavals = TRUE)
is_fill <- stored == ncatt_get(bh, "salinity", "_FillValue")$value  # exact fill value from the file
cat("  rows equal to the fill value:", sum(is_fill), "\n")
cat("  range of the other rows:", sprintf("%.2f", min(stored[!is_fill])), "to",
    sprintf("%.2f", max(stored[!is_fill])), "\n")
flag <- ncvar_get(bh, "salinity_qartod_summary_flag")
values <- ncatt_get(bh, "salinity_qartod_summary_flag", "flag_values")$value
meanings <- strsplit(ncatt_get(bh, "salinity_qartod_summary_flag", "flag_meanings")$value, " ")[[1]]
cat("  salinity summary flags:\n")
for (k in seq_along(values)) {
  cat(sprintf("    %d %s: %d\n", values[k], meanings[k], sum(flag == values[k])))
}
nc_close(bh)

# --- Argo uses a different time origin and character flags.
ar <- nc_open(file.path(DATA, "argo_D1902311_113.nc"))
units <- ncatt_get(ar, "JULD", "units")$value
jv <- ncvar_get(ar, "JULD")[1]
cat("Argo JULD\n")
cat("  units:", units, "\n")
cat("  stored value:", sprintf("%.12f", jv), "\n")
cat("  decoded:", format(cf_time(jv, units), "%Y-%m-%d %H:%M:%S"), "\n")
# ncdf4 joins the character dimension, so each profile is one string.
qc <- ncvar_get(ar, "PSAL_ADJUSTED_QC")[2]
chars <- strsplit(qc, "")[[1]]
tab <- table(chars)
labels <- ifelse(names(tab) == " ", "blank", names(tab))
cat("  PSAL_ADJUSTED_QC characters in profile 2:",
    paste(sprintf("'%s'=%d", labels, as.integer(tab)), collapse = ", "), "\n")
nc_close(ar)
