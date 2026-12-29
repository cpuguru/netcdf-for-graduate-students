# Part 4: reading, subsetting, and missing data (R)
# Run from the scripts folder: Rscript part4_reading_subsetting_r.R
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
DATA <- if (length(script)) file.path(dirname(normalizePath(script)), "..", "data") else file.path("..", "data")

# --- Blue Hen: one profile, 428 rows.
bh <- nc_open(file.path(DATA, "bluehen_profile.nc"))
depth <- ncvar_get(bh, "depth")
temp <- ncvar_get(bh, "temperature")
salt <- ncvar_get(bh, "salinity")
flag <- ncvar_get(bh, "salinity_qartod_summary_flag")
time <- ncvar_get(bh, "time")
cat("Blue Hen profile:", length(depth), "rows\n")

# The failed salinity reading has flag 4.
bad <- which(!is.na(salt) & flag == 4)
for (k in bad) {
  when <- as.POSIXct(time[k], origin = "1970-01-01", tz = "UTC")
  cat(sprintf("  row %d: profile midpoint %sZ  depth %.2f m  salinity %.2f  flag %d\n", k,
              format(when, "%Y-%m-%dT%H:%M:%S"), depth[k], salt[k], flag[k]))
}

# Keep rows with data, a good salinity flag (1), and depth at or below 0 m.
keep <- !is.na(salt) & !is.na(temp) & !is.na(depth) & flag == 1 & depth >= 0
cat(sprintf("  kept %d of %d rows\n", sum(keep), length(depth)))
cat(sprintf("  salinity kept: %.2f to %.2f\n", min(salt[keep]), max(salt[keep])))
cat(sprintf("  temperature kept: %.2f to %.2f\n", min(temp[keep]), max(temp[keep])))
nc_close(bh)

# --- OISST: subset by coordinate values, not by index.
nc <- nc_open(file.path(DATA, "oisst_20260601.nc"))
lat <- ncvar_get(nc, "lat")
lon <- ncvar_get(nc, "lon")
ilat <- which(lat >= 30 & lat <= 45)
ilon <- which(lon >= 280 & lon <= 300)
# ncdf4 stores sst as lon by lat after dropping the length 1 time and depth dimensions.
# start and count follow the R dimension order: lon first, then lat.
sub <- ncvar_get(nc, "sst", start = c(ilon[1], ilat[1], 1, 1),
                count = c(length(ilon), length(ilat), 1, 1))
cat("OISST subset\n")
cat(sprintf("  latitude %.3f to %.3f, longitude %.3f to %.3f\n",
            lat[ilat[1]], lat[tail(ilat, 1)], lon[ilon[1]], lon[tail(ilon, 1)]))
cat("  shape (lon, lat):", paste(dim(sub), collapse = ", "), "\n")
cat("  missing cells:", sum(is.na(sub)), "\n")
cat(sprintf("  sst: min %.2f, mean %.2f, max %.2f degrees C\n",
            min(sub, na.rm = TRUE), mean(sub, na.rm = TRUE), max(sub, na.rm = TRUE)))

# One grid cell by coordinate value.
i <- which.min(abs(lat - 35.125))
j <- which.min(abs(lon - 285.125))
sst <- ncvar_get(nc, "sst", start = c(j, i, 1, 1), count = c(1, 1, 1, 1))
cat(sprintf("  cell at %.3f N, %.3f E: %.2f\n", lat[i], lon[j], sst))
nc_close(nc)
