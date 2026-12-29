# Part 6: writing netCDF files, compression, chunking, remote access,
# and reading a file in pieces (R).
# Run from the scripts folder: Rscript part6_writing_remote_r.R
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
HERE <- if (length(script)) dirname(normalizePath(script)) else "."
DATA <- file.path(HERE, "..", "data")
OUT <- file.path(HERE, "..", "output")
dir.create(OUT, showWarnings = FALSE)

# --- 1. Build a regional subset of OISST to write out.
src <- nc_open(file.path(DATA, "oisst_20260601.nc"))
lat <- ncvar_get(src, "lat")
lon <- ncvar_get(src, "lon")
ilat <- which(lat >= 30 & lat <= 45)
ilon <- which(lon >= 280 & lon <= 300)
sst <- ncvar_get(src, "sst")[ilon, ilat]          # (lon, lat), decoded, NA for missing
lat_sub <- lat[ilat]
lon_sub <- lon[ilon]
time_days <- ncvar_get(src, "time")
nc_close(src)

write_subset <- function(path, v4, compression, chunks = NA) {
  # ncdf4 lists dimensions in R order, with the unlimited dimension last.
  tdim <- ncdim_def("time", "days since 1978-01-01 12:00:00", time_days, unlim = TRUE)
  latdim <- ncdim_def("lat", "degrees_north", lat_sub)
  londim <- ncdim_def("lon", "degrees_east", lon_sub)
  v <- ncvar_def("sst", "degree_C", list(londim, latdim, tdim), missval = -999,
                 prec = "float", compression = compression, chunksizes = chunks)
  nc <- nc_create(path, list(v), force_v4 = v4)
  ncvar_put(nc, v, ifelse(is.na(sst), -999, sst))
  ncatt_put(nc, "time", "standard_name", "time")
  ncatt_put(nc, "time", "calendar", "standard")
  ncatt_put(nc, "time", "axis", "T")
  ncatt_put(nc, "lat", "standard_name", "latitude")
  ncatt_put(nc, "lat", "axis", "Y")
  ncatt_put(nc, "lon", "standard_name", "longitude")
  ncatt_put(nc, "lon", "axis", "X")
  ncatt_put(nc, "sst", "standard_name", "sea_surface_temperature")
  ncatt_put(nc, "sst", "long_name", "Daily sea surface temperature")
  ncatt_put(nc, "sst", "coordinates", "time lat lon")
  ncatt_put(nc, 0, "Conventions", "CF-1.14, ACDD-1.3")
  ncatt_put(nc, 0, "title", "NOAA OISST v2.1 sea surface temperature, 1 June 2026, western North Atlantic subset")
  ncatt_put(nc, 0, "keywords", "Oceans > Ocean Temperature > Sea Surface Temperature")
  ncatt_put(nc, 0, "summary", paste("Subset of the NOAA 1/4 degree daily OISST analysis for 1 June 2026,",
                                    "30 to 45 N and 280 to 300 E, written for the OceanBytes netCDF series."))
  ncatt_put(nc, 0, "source", "NOAA/NCEI OISST v2.1 AVHRR only, oisst-avhrr-v02r01.20260601.nc")
  ncatt_put(nc, 0, "history", "Subset written from the NCEI daily file; missing land cells stored as -999.")
  ncatt_put(nc, 0, "geospatial_lat_min", min(lat_sub))
  ncatt_put(nc, 0, "geospatial_lat_max", max(lat_sub))
  ncatt_put(nc, 0, "geospatial_lon_min", min(lon_sub))
  ncatt_put(nc, 0, "geospatial_lon_max", max(lon_sub))
  nc_close(nc)
}

cat("Writing the regional subset\n")
write_subset(file.path(OUT, "oisst_subset_classic_r.nc"), FALSE, NA)
write_subset(file.path(OUT, "oisst_subset_netcdf4_r.nc"), TRUE, NA)
write_subset(file.path(OUT, "oisst_subset_compressed_r.nc"), TRUE, 4)
write_subset(file.path(OUT, "oisst_subset_chunked_r.nc"), TRUE, 4, c(10, 10, 1))
for (f in c("oisst_subset_classic_r.nc", "oisst_subset_netcdf4_r.nc", "oisst_subset_compressed_r.nc", "oisst_subset_chunked_r.nc")) {
  cat(sprintf("  %s: %d bytes\n", f, file.size(file.path(OUT, f))))
}

# The compressed netCDF-4 subset is larger than the classic subset, but that
# comparison changes both the format and the compression. The netCDF-4 file
# without compression shows the overhead of the format on its own.
# Repeat with the full global field, 720 x 1440 cells.
src <- nc_open(file.path(DATA, "oisst_20260601.nc"))
glob <- ncvar_get(src, "sst")
glat <- ncdim_def("lat", "degrees_north", ncvar_get(src, "lat"))
glon <- ncdim_def("lon", "degrees_east", ncvar_get(src, "lon"))
nc_close(src)
cat("Writing the full global field\n")
for (cfg in list(list("classic, no compression", "oisst_global_classic_r.nc", FALSE, NA),
                 list("netCDF-4, compression level 4", "oisst_global_compressed_r.nc", TRUE, 4))) {
  v <- ncvar_def("sst", "degree_C", list(glon, glat), missval = -999, prec = "float",
                 compression = cfg[[4]])
  path <- file.path(OUT, cfg[[2]])
  nc <- nc_create(path, v, force_v4 = cfg[[3]])
  ncvar_put(nc, v, ifelse(is.na(glob), -999, glob))
  nc_close(nc)
  cat(sprintf("  %s: %s, %d bytes\n", cfg[[1]], cfg[[2]], file.size(path)))
}

# Read the written file back and check it against the source subset.
chk <- nc_open(file.path(OUT, "oisst_subset_compressed_r.nc"))
back <- ncvar_get(chk, "sst")
# Values are stored as 32-bit floats, so compare with a small tolerance.
same <- identical(is.na(back), is.na(sst)) &&
  max(abs(back - sst), na.rm = TRUE) < 1e-5
cat("  read back matches the source subset:", same, "\n")
cat("  chunking of sst:", paste(chk$var$sst$chunksizes, collapse = ", "),
    " compression:", chk$var$sst$compression, "\n")
nc_close(chk)

# --- 2. Remote access: one profile from the IOOS Glider DAC through ERDDAP.
url <- paste0("https://gliders.ioos.us/erddap/tabledap/ud_134-20111221T2030-delayed.nc",
              "?time,depth,temperature,salinity,salinity_qartod_summary_flag&profile_id=1324502805")
remote_file <- file.path(OUT, "bluehen_profile_remote_r.nc")
download.file(url, remote_file, mode = "wb", quiet = TRUE)
remote <- nc_open(remote_file)
s <- ncvar_get(remote, "salinity")
flag <- ncvar_get(remote, "salinity_qartod_summary_flag")
cat("Remote Blue Hen profile from ERDDAP\n")
cat("  rows:", length(s), " salinity fill rows:", sum(is.na(s)),
    " rows with salinity flag 4:", sum(flag == 4), "\n")
nc_close(remote)

# --- 3. Larger than memory: read the Blue Hen deployment in blocks of rows.
dep <- nc_open(file.path(DATA, "bluehen_deployment_subset.nc"))
n <- dep$dim$row$len
block <- 100000
total <- 0
count <- 0
for (start in seq(1, n, by = block)) {
  len <- min(block, n - start + 1)
  temp <- ncvar_get(dep, "temperature", start = start, count = len)
  flag <- ncvar_get(dep, "temperature_qartod_summary_flag", start = start, count = len)
  good <- is.finite(temp) & !is.na(flag) & flag == 1
  total <- total + sum(temp[good])
  count <- count + sum(good)
}
if (count == 0) stop("No good temperature rows")
cat("Blue Hen deployment read in blocks of", format(block, scientific = FALSE), "rows\n")
cat(sprintf("  rows: %d, good temperature rows: %d, mean good temperature: %.4f\n", n, count, total / count))
nc_close(dep)

# The block mean gives every good reading the same weight. Average each profile
# first to give every profile the same weight.
dep <- nc_open(file.path(DATA, "bluehen_deployment_subset.nc"))
pid <- ncvar_get(dep, "profile_id")
temp <- ncvar_get(dep, "temperature")
flag <- ncvar_get(dep, "temperature_qartod_summary_flag")
nc_close(dep)
good <- is.finite(temp) & !is.na(flag) & flag == 1
starts <- c(1, which(diff(pid) != 0) + 1)
ends <- c(starts[-1] - 1, length(pid))
per_profile <- vapply(seq_along(starts), function(b) {
  s <- starts[b]:ends[b]
  if (any(good[s])) mean(temp[s][good[s]]) else NA_real_
}, 0)
counts <- vapply(seq_along(starts), function(b) sum(good[starts[b]:ends[b]]), 0)
counts <- counts[counts > 0]
cat(sprintf("  mean of profile means: %.4f\n", mean(per_profile, na.rm = TRUE)))
cat(sprintf("  good readings per profile: %d to %d\n", min(counts), max(counts)))
