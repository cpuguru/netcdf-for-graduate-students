# Part 7: combining files and time series (R)
# Run from the scripts folder: Rscript part7_combining_files_r.R
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
HERE <- if (length(script)) file.path(dirname(normalizePath(script)), "..") else ".."
DATA <- file.path(HERE, "data")
OUT <- file.path(HERE, "output")
dir.create(OUT, showWarnings = FALSE)
files <- sort(list.files(DATA, pattern = "^oisst-avhrr-v02r01\\.2026060[1-7]\\.nc$", full.names = TRUE))
cat("files:", length(files), "\n")

# --- Check that the files agree before combining them.
# The metadata and coordinates that must match across files.
signature <- function(nc) {
  sig <- list(format = nc$format)
  sig$dimensions <- vapply(nc$dim, function(d) d$len, 0)
  coords <- names(Filter(function(d) isTRUE(d$create_dimvar), nc$dim))
  sig$variables <- c(coords, names(nc$var))
  for (name in sig$variables) {
    if (name %in% names(nc$var)) {
      v <- nc$var[[name]]
      axes <- vapply(v$dim, function(d) d$name, "")
      prec <- v$prec
    } else {
      # Coordinate variables are stored in nc$dim, and ncdf4 does not record their type there.
      axes <- name
      prec <- NA
    }
    sig[[name]] <- list(dims = axes, prec = prec, atts = ncatt_get(nc, name))
  }
  for (name in c("lat", "lon", "zlev")) sig[[paste(name, "values")]] <- ncvar_get(nc, name)
  sig[["time units"]] <- ncatt_get(nc, "time", "units")$value
  cal <- ncatt_get(nc, "time", "calendar")
  sig$calendar <- if (cal$hasatt) cal$value else "standard"
  sig
}

ref <- nc_open(files[1])
ref_sig <- signature(ref)
lat <- ncvar_get(ref, "lat")
lon <- ncvar_get(ref, "lon")
tunits <- ncatt_get(ref, "time", "units")$value
nc_close(ref)

problems <- 0
times <- numeric(length(files))
for (k in seq_along(files)) {
  nc <- nc_open(files[k])
  if (!identical(signature(nc), ref_sig)) {
    problems <- problems + 1
    cat("  metadata or grid differs:", basename(files[k]), "\n")
  }
  times[k] <- ncvar_get(nc, "time")
  nc_close(nc)
}
cat("files whose metadata or grid differs from the first file:", problems, "\n")

# The time units are "days since 1978-01-01 12:00:00".
origin <- as.POSIXct("1978-01-01 12:00:00", tz = "UTC")
dates <- origin + times * 86400
steps <- diff(times)
cat("time values:", paste(sprintf("%.0f", times), collapse = ", "), "\n")
cat(sprintf("first day: %s, last day: %s\n", format(dates[1], "%Y-%m-%d %H:%M", tz = "UTC"),
            format(dates[length(dates)], "%Y-%m-%d %H:%M", tz = "UTC")))
cat("days in order, one day apart:", all(steps == 1), "\n")
if (length(files) != 7 || problems > 0 || !identical(as.numeric(times), as.numeric(17683:17689))) {
  stop("These files are not the expected week of 1 to 7 June 2026")
}

# --- Combine the daily fields along time. In R the array is lon by lat by time.
cube <- array(NA_real_, c(length(lon), length(lat), length(files)))
for (k in seq_along(files)) {
  nc <- nc_open(files[k])
  cube[, , k] <- ncvar_get(nc, "sst")
  nc_close(nc)
}
cat("combined shape (lon, lat, time):", paste(dim(cube), collapse = ", "), "\n")

# --- Daily mean in the Part 4 box, 30 to 45 N and 280 to 300 E.
ilat <- which(lat >= 30 & lat <= 45)
ilon <- which(lon >= 280 & lon <= 300)
box <- cube[ilon, ilat, ]
cat("box shape (lon, lat):", paste(dim(box)[1:2], collapse = ", "), "\n")
cat("date        valid cells  mean sst\n")
daily <- numeric(length(files))
for (k in seq_along(files)) {
  daily[k] <- mean(box[, , k], na.rm = TRUE)
  cat(sprintf("%s  %11d  %8.2f\n", format(dates[k], "%Y-%m-%d", tz = "UTC"),
              sum(!is.na(box[, , k])), daily[k]))
}
cat(sprintf("change from first to last day: %+.2f\n", daily[length(daily)] - daily[1]))
cat(sprintf("mean of the daily means: %.2f\n", mean(daily)))

# --- Weekly mean at each cell, and the number of valid days.
valid_days <- apply(!is.na(cube), c(1, 2), sum)
weekly <- apply(cube, c(1, 2), mean, na.rm = TRUE)
counts <- table(factor(valid_days, levels = 0:7))
cat("global cells by number of valid days, 0 to 7:", paste(counts, collapse = " "), "\n")

# Mean of a (lon, lat) field weighted by cos(latitude), skipping missing cells.
area_weighted_mean <- function(field, lat) {
  w <- matrix(cos(lat * pi / 180), nrow = nrow(field), ncol = ncol(field), byrow = TRUE)
  valid <- !is.na(field)
  sum(field[valid] * w[valid]) / sum(w[valid])
}
cat(sprintf("weekly mean of the global field, weighted by cos(latitude): %.2f\n",
            area_weighted_mean(weekly, lat)))
cat(sprintf("weekly mean in the box: %.2f\n", mean(weekly[ilon, ilat], na.rm = TRUE)))

# --- Write the combined week to one file.
# ncdf4 reverses the file's dimension order, so time comes first on disk and last in R.
out_path <- file.path(OUT, "oisst_week_r.nc")
tdim <- ncdim_def("time", tunits, times, unlim = TRUE)
latdim <- ncdim_def("lat", "degrees_north", lat)
londim <- ncdim_def("lon", "degrees_east", lon)
v <- ncvar_def("sst", "degree_C", list(londim, latdim, tdim), missval = -999,
               prec = "float", compression = 4)
m <- ncvar_def("mean_sst", "degree_C", list(londim, latdim), missval = -999,
               prec = "float", compression = 4)
n <- ncvar_def("valid_days", "1", list(londim, latdim), missval = NULL,
               prec = "integer", compression = 4)
nc <- nc_create(out_path, list(v, m, n), force_v4 = TRUE)
ncvar_put(nc, v, ifelse(is.na(cube), -999, cube))
ncvar_put(nc, m, ifelse(is.na(weekly), -999, weekly))
ncvar_put(nc, n, valid_days)
ncatt_put(nc, "time", "standard_name", "time")
ncatt_put(nc, "time", "long_name", "Center time of the day")
ncatt_put(nc, "lat", "standard_name", "latitude")
ncatt_put(nc, "lon", "standard_name", "longitude")
ncatt_put(nc, "sst", "standard_name", "sea_surface_temperature")
ncatt_put(nc, "sst", "long_name", "Daily sea surface temperature")
ncatt_put(nc, "mean_sst", "standard_name", "sea_surface_temperature")
ncatt_put(nc, "mean_sst", "long_name", "Mean sea surface temperature over the seven days")
ncatt_put(nc, "mean_sst", "cell_methods", "time: mean")
ncatt_put(nc, "valid_days", "long_name", "Number of days with a valid sea surface temperature")
ncatt_put(nc, 0, "Conventions", "CF-1.14, ACDD-1.3")
ncatt_put(nc, 0, "title", "NOAA OISST v2.1 sea surface temperature, 1 to 7 June 2026, combined daily files")
ncatt_put(nc, 0, "source", "NOAA OISST Version 2.1, AVHRR only, daily files for 1 to 7 June 2026")
nc_close(nc)

nc <- nc_open(out_path)
back <- ncvar_get(nc, "sst")
cat("read back shape (lon, lat, time):", paste(dim(back), collapse = ", "), "\n")
cat("read back matches the combined data:",
    identical(is.na(back), is.na(cube)) &&
      max(abs(back[!is.na(back)] - cube[!is.na(cube)])) < 1e-5, "\n")
nc_close(nc)

# --- Plot the daily mean in the box.
png(file.path(OUT, "oisst_week_box_r.png"), width = 840, height = 600, res = 120)
plot(as.integer(format(dates, "%d", tz = "UTC")), daily, type = "o", pch = 16,
     xlab = "Day of June 2026", ylab = "Mean SST in the box (degrees C)",
     main = "OISST, 30 to 45 N, 80 to 60 W")
invisible(dev.off())
cat("plot saved: oisst_week_box_r.png\n")
