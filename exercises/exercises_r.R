# Solutions to the netCDF series exercises (R, ncdf4)
# Run from the exercises folder: Rscript exercises_r.R
# The data files are read from ../data.
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
HERE <- if (length(script)) dirname(normalizePath(script)) else getwd()
DATA <- file.path(HERE, "..", "data")
WEEK <- file.path(HERE, "..", "data")
OUT <- file.path(HERE, "..", "output")
dir.create(OUT, showWarnings = FALSE)

att <- function(nc, var, name) ncatt_get(nc, var, name)$value
fmt_utc <- function(x, f = "%Y-%m-%d %H:%M:%S") format(x, f, tz = "UTC")

# ---------------------------------------------------------------- Part 1
cat("Exercise 1.1: read a header\n")
ar <- nc_open(file.path(DATA, "argo_D1902311_113.nc"), readunlim = FALSE, suppress_dimvals = TRUE)
formats <- c(NC_FORMAT_CLASSIC = "NETCDF3_CLASSIC")
cat("  format:", formats[[ar$format]], "\n")
cat("  dimensions:", ar$ndims, " variables:", ar$nvars, "\n")
cat("  N_PROF:", ar$dim$N_PROF$len, " N_LEVELS:", ar$dim$N_LEVELS$len, "\n")
cat("  unlimited:", paste(names(Filter(function(d) d$unlim, ar$dim)), collapse = ", "), "\n")
# ncdf4 lists a variable's dimensions in reverse file order.
r_order <- vapply(ar$var$TEMP$dim, function(d) d$name, "")
cat("  TEMP units:", ar$var$TEMP$units, " dimensions:", paste(rev(r_order), collapse = ", "), "\n")
cat("  Conventions:", att(ar, 0, "Conventions"), "\n")
cat("  institution:", att(ar, 0, "institution"), "\n")
nc_close(ar)

cat("Exercise 1.2: one profile, one deployment\n")
p <- nc_open(file.path(DATA, "bluehen_profile.nc"))
d <- nc_open(file.path(DATA, "bluehen_deployment_subset.nc"))
rp <- p$dim$row$len
rd <- d$dim$row$len
cat(sprintf("  profile: rows %d, variables %d\n", rp, p$nvars))
cat(sprintf("  deployment: rows %d, variables %d\n", rd, d$nvars))
cat("  only in the deployment file:", paste(setdiff(names(d$var), names(p$var)), collapse = ", "), "\n")
cat("  deployment coverage:", att(d, 0, "time_coverage_start"), "to", att(d, 0, "time_coverage_end"), "\n")
cat(sprintf("  share of the deployment rows in the one profile: %.4f percent, about 1 row in %.0f\n",
            100 * rp / rd, rd / rp))
nc_close(p)
nc_close(d)

# ---------------------------------------------------------------- Part 2
cat("Exercise 2.1: how big should this file be?\n")
nc <- nc_open(file.path(DATA, "oisst_20260601.nc"))
cells <- prod(nc$var$sst$varsize)
cat("  cells in sst:", cells, "\n")
for (name in c("sst", "anom", "err", "ice")) {
  v <- nc$var[[name]]
  cat(sprintf("  %s: stored as %s, dimensions %s\n", name, v$prec,
              paste(rev(v$varsize), collapse = ", ")))
}
cat("  four variables as stored, uncompressed:", cells * 2 * 4, "bytes\n")
cat("  four variables as 32 bit floats:", cells * 4 * 4, "bytes\n")
size <- file.size(file.path(DATA, "oisst_20260601.nc"))
cat(sprintf("  file size: %.0f bytes, %.2f times smaller than the stored arrays\n", size, cells * 8 / size))

cat("Exercise 2.2: the same cell in two languages\n")
lat <- ncvar_get(nc, "lat")
lon <- ncvar_get(nc, "lon")
sst <- ncvar_get(nc, "sst", collapse_degen = FALSE)   # lon, lat, zlev, time
cat(sprintf("  sst[1201, 501, 1, 1]: %.3f N, %.3f E, %.2f degrees C\n",
            lat[501], lon[1201], sst[1201, 501, 1, 1]))
cat("  same cell in Python: [0, 0, 500, 1200]\n")
cat(sprintf("  latitude and longitude indices not raised by 1: sst[1200, 500, 1, 1] = %.2f degrees C at %.3f N, %.3f E\n",
            sst[1200, 500, 1, 1], lat[500], lon[1200]))
show_error <- function(expr) tryCatch({ expr; "no error" }, error = function(e) conditionMessage(e))
cat("  swapped latitude and longitude:", show_error(sst[501, 1201, 1, 1]), "\n")
cat("  index 0 in R returns", length(sst[1200, 500, 0, 0]), "values\n")

# ---------------------------------------------------------------- Part 3
cat("Exercise 3.1: unpack by hand, then question the units\n")
i <- which(abs(lat - 40.125) < 1e-3)
j <- which(abs(lon - 290.125) < 1e-3)
cat(sprintf("  cell: %.3f N, %.3f E, Python [0, 0, %d, %d], R [%d, %d, 1, 1]\n",
            lat[i], lon[j], i - 1, j - 1, j, i))
vals <- c()
for (name in c("sst", "anom", "err")) {
  stored <- ncvar_get(nc, name, start = c(j, i, 1, 1), count = c(1, 1, 1, 1), raw_datavals = TRUE)
  scale <- att(nc, name, "scale_factor")
  offset <- att(nc, name, "add_offset")
  lib <- ncvar_get(nc, name, start = c(j, i, 1, 1), count = c(1, 1, 1, 1))
  vals[name] <- stored * scale + offset
  cat(sprintf("  %s: stored %d, scale %.2f, offset %.2f, unpacked %.2f, library %.2f\n",
              name, stored, scale, offset, vals[name], lib))
}
cat(sprintf("  long term average, sst minus anom: %.2f degrees C\n", vals["sst"] - vals["anom"]))
ice <- ncvar_get(nc, "ice")
cat(sprintf("  ice units '%s', unpacked range %.2f to %.2f\n", att(nc, "ice", "units"),
            min(ice, na.rm = TRUE), max(ice, na.rm = TRUE)))

cat("Exercise 3.2: three clocks\n")
# Decode from the units attribute. This handles the seconds and days used here.
decode <- function(h, name) {
  units <- att(h, name, "units")
  parts <- strsplit(units, " since ", fixed = TRUE)[[1]]
  seconds <- switch(parts[1], days = 86400, seconds = 1, stop("unsupported unit"))
  origin <- sub("( UTC|Z)$", "", sub("T", " ", parts[2], fixed = TRUE))
  x <- ncvar_get(h, name)[1]
  list(x = x, units = units, when = as.POSIXct(origin, tz = "UTC") + seconds * x)
}
bh <- nc_open(file.path(DATA, "bluehen_profile.nc"))
ar <- nc_open(file.path(DATA, "argo_D1902311_113.nc"))
for (item in list(list("OISST time", nc, "time"), list("Blue Hen time", bh, "time"),
                  list("Argo JULD", ar, "JULD"))) {
  r <- decode(item[[2]], item[[3]])
  cat(sprintf("  %s: %.15g %s -> %s\n", item[[1]], r$x, r$units, fmt_utc(r$when)))
}
ju <- decode(ar, "JULD")
jl <- decode(ar, "JULD_LOCATION")
cat(sprintf("  position fix minus profile time: %.0f seconds\n", as.numeric(jl$when - ju$when, units = "secs")))
wrong <- as.POSIXct("1970-01-01", tz = "UTC") + ju$x * 86400
cat(sprintf("  Argo JULD read as days since 1970: %s, %.0f days later\n", fmt_utc(wrong, "%Y-%m-%d"),
            as.numeric(wrong - ju$when, units = "days")))
cat("  distinct Blue Hen time values:", length(unique(ncvar_get(bh, "time"))), "\n")
cat("  time comment:", att(bh, "time", "comment"), "\n")
nc_close(ar)

# ---------------------------------------------------------------- Part 4
cat("Exercise 4.1: what does your flag rule change?\n")
# raw_datavals keeps the stored salinity, and ncdf4 does not apply the reversed valid range.
salt <- ncvar_get(bh, "salinity", raw_datavals = TRUE)
sfill <- att(bh, "salinity", "_FillValue")
depth <- ncvar_get(bh, "depth")
flag <- ncvar_get(bh, "salinity_qartod_summary_flag")
upper <- !is.na(salt) & salt != sfill & !is.na(depth) & depth >= 0 & depth <= 10
rules <- list("A: every value present" = upper,
              "B: drop flag 4" = upper & !is.na(flag) & flag != 4,
              "C: flag 1 only" = upper & !is.na(flag) & flag == 1)
stats <- list()
for (label in names(rules)) {
  x <- salt[rules[[label]]]
  stats[[substr(label, 1, 1)]] <- c(length(x), mean(x), sd(x))
  cat(sprintf("  %s: n %d, mean %.3f, sample sd %.3f, min %.2f, max %.2f\n",
              label, length(x), mean(x), sd(x), min(x), max(x)))
}
cat(sprintf("  dropping the failed value changes the mean by %.3f and divides the sd by %.1f\n",
            stats$B[2] - stats$A[2], stats$A[3] / stats$B[3]))
cat(sprintf("  also dropping the suspect value changes the mean by %.4f\n", stats$C[2] - stats$B[2]))
nc_close(bh)

png(file.path(OUT, "exercise_4_1_r.png"), width = 1080, height = 540, res = 120)
par(mfrow = c(1, 2))
cols <- c("1" = "blue", "3" = "orange", "4" = "red")
for (label in names(rules)[1:2]) {
  ok <- rules[[label]]
  plot(salt[ok], depth[ok], pch = 16, col = cols[as.character(flag[ok])], ylim = c(10.5, -0.5),
       xlab = "Practical salinity", ylab = "Depth (m)", main = label)
  if (any(flag[ok] == 4)) legend("bottomleft", paste("flag", c(1, 3, 4)), col = cols, pch = 16)
}
invisible(dev.off())

cat("Exercise 4.2: a box in the Gulf of Mexico\n")
ilat <- which(lat >= 24 & lat <= 28)
ilon <- which(lon >= 265 & lon <= 275)
sub <- ncvar_get(nc, "sst", start = c(ilon[1], ilat[1], 1, 1),
                 count = c(length(ilon), length(ilat), 1, 1))
cat(sprintf("  R: start = c(%d, %d, 1, 1), count = c(%d, %d, 1, 1), shape (lon, lat) %s\n",
            ilon[1], ilat[1], length(ilon), length(ilat), paste(dim(sub), collapse = ", ")))
cat(sprintf("  Python slices: [0, 0, %d:%d, %d:%d]\n", ilat[1] - 1, tail(ilat, 1),
            ilon[1] - 1, tail(ilon, 1)))
cat("  missing cells:", sum(is.na(sub)), "\n")
cat(sprintf("  min %.2f, mean %.2f, max %.2f degrees C\n",
            min(sub, na.rm = TRUE), mean(sub, na.rm = TRUE), max(sub, na.rm = TRUE)))
hits <- which(sub == max(sub, na.rm = TRUE), arr.ind = TRUE)   # columns: longitude, latitude
cat("  cells that share the maximum:", nrow(hits), "\n")
for (k in seq_len(nrow(hits))) {
  lo <- lon[ilon[hits[k, 1]]]
  cat(sprintf("  warmest cell: %.3f N, %.3f E, %.3f W\n", lat[ilat[hits[k, 2]]], lo, 360 - lo))
}

# ---------------------------------------------------------------- Part 5
cat("Exercise 5.1: how much of the ocean has sea ice?\n")
sst_raw <- ncvar_get(nc, "sst", raw_datavals = TRUE)          # lon by lat
ice_raw <- ncvar_get(nc, "ice", raw_datavals = TRUE)
ocean <- sst_raw != att(nc, "sst", "_FillValue")
icy <- ocean & ice_raw != att(nc, "ice", "_FillValue") & ice_raw >= 15
# Rows are longitudes, so each latitude weight fills one column.
w <- matrix(cos(lat * pi / 180), nrow = length(lon), ncol = length(lat), byrow = TRUE)
cat(sprintf("  ocean cells %d, icy cells %d\n", sum(ocean), sum(icy)))
cat(sprintf("  share by counting cells: %.2f percent\n", 100 * sum(icy) / sum(ocean)))
cat(sprintf("  share by area, weighted by cos(latitude): %.2f percent\n", 100 * sum(w[icy]) / sum(w[ocean])))
north <- icy
north[, lat <= 0] <- FALSE
cat(sprintf("  north: %d icy cells, %.1f percent of icy cells, %.1f percent of icy area\n",
            sum(north), 100 * sum(north) / sum(icy), 100 * sum(w[north]) / sum(w[icy])))
dec <- ncvar_get(nc, "ice")
decoded <- ocean & !is.na(dec) & dec >= 0.15
cat("  cells stored as exactly 15:", sum(ocean & ice_raw == 15), "\n")
cat("  cells with decoded ice >= 0.15:", sum(decoded), "\n")
nc_close(nc)

cat("Exercise 5.2: from profiles to a time series\n")
dep <- nc_open(file.path(DATA, "bluehen_deployment_subset.nc"))
pid <- ncvar_get(dep, "profile_id")
tsec <- ncvar_get(dep, "time")
z <- ncvar_get(dep, "depth")
temp <- ncvar_get(dep, "temperature")
tflag <- ncvar_get(dep, "temperature_qartod_summary_flag")
ok <- !is.na(temp) & !is.na(z) & z >= 0 & z <= 10 & !is.na(tflag) & tflag == 1
prof <- aggregate(temp[ok], list(profile = pid[ok]), mean)
names(prof)[2] <- "mean"
# The profile time is the midpoint, repeated on every row of the profile.
first <- !duplicated(pid)
pday <- fmt_utc(as.POSIXct(tsec[first], origin = "1970-01-01", tz = "UTC"), "%Y-%m-%d")
prof$day <- pday[match(prof$profile, pid[first])]
days <- aggregate(prof$mean, list(day = prof$day), function(x) c(n = length(x), mean = mean(x)))
cat(sprintf("  readings used: %d, profiles with at least one: %d\n", sum(ok), nrow(prof)))
for (k in seq_len(nrow(days))) {
  cat(sprintf("  %s: %3d profiles, mean %6.2f\n", days$day[k], days$x[k, "n"], days$x[k, "mean"]))
}
dm <- days$x[, "mean"]
k <- which.min(dm)
cat(sprintf("  coldest day: %s, %.2f; last day %s, %.2f; difference %.2f\n",
            days$day[k], dm[k], tail(days$day, 1), tail(dm, 1), tail(dm, 1) - dm[k]))
cat(sprintf("  mean of all readings: %.3f\n", mean(temp[ok])))
cat(sprintf("  mean of profile means: %.3f\n", mean(prof$mean)))
cat(sprintf("  mean of daily means: %.3f\n", mean(dm)))
la <- ncvar_get(dep, "latitude")
lo <- ncvar_get(dep, "longitude")
cat(sprintf("  latitude of the readings used: %.3f to %.3f\n", min(la[ok], na.rm = TRUE), max(la[ok], na.rm = TRUE)))
cat(sprintf("  longitude of the readings used: %.3f to %.3f\n", min(lo[ok], na.rm = TRUE), max(lo[ok], na.rm = TRUE)))

png(file.path(OUT, "exercise_5_2_r.png"), width = 840, height = 600, res = 120)
plot(seq_along(dm), dm, type = "o", pch = 16, xaxt = "n",
     xlab = "Profile midpoint date (UTC), month-day", ylab = "Mean temperature, 0 to 10 m (degrees C)")
axis(1, at = seq_along(dm), labels = substring(days$day, 6), las = 2)
points(k, dm[k], pch = 16, col = "red")
invisible(dev.off())

# ---------------------------------------------------------------- Part 6
cat("Exercise 6.1: write a file a stranger can use\n")
ar <- nc_open(file.path(DATA, "argo_D1902311_113.nc"))
# ncdf4 returns levels by profiles. Column 1 is the first profile.
pres <- ncvar_get(ar, "PRES_ADJUSTED")[, 1]
temp <- ncvar_get(ar, "TEMP_ADJUSTED")[, 1]
psal <- ncvar_get(ar, "PSAL_ADJUSTED")[, 1]
chars <- function(name) strsplit(ncvar_get(ar, name)[1], "")[[1]]
good <- !is.na(pres) & !is.na(temp) & !is.na(psal) &
  chars("PRES_ADJUSTED_QC") == "1" & chars("TEMP_ADJUSTED_QC") == "1" & chars("PSAL_ADJUSTED_QC") == "1"
P <- pres[good]
T <- temp[good]
S <- psal[good]
juld <- ncvar_get(ar, "JULD")[1]
junits <- att(ar, "JULD", "units")
plat <- ncvar_get(ar, "LATITUDE")[1]
plon <- ncvar_get(ar, "LONGITUDE")[1]
platform <- trimws(ncvar_get(ar, "PLATFORM_NUMBER")[1])
cycle <- ncvar_get(ar, "CYCLE_NUMBER")[1]
nc_close(ar)

path61 <- file.path(OUT, "exercise_6_1_r.nc")
pdim <- ncdim_def("pressure", "dbar", P)
tv <- ncvar_def("temperature", "degree_Celsius", list(pdim), missval = NULL, prec = "float")
sv <- ncvar_def("salinity", "1", list(pdim), missval = NULL, prec = "float")
out <- nc_create(path61, list(tv, sv), force_v4 = TRUE)
tm <- ncvar_def("time", junits, list(), missval = NULL, prec = "double")
yv <- ncvar_def("latitude", "degrees_north", list(), missval = NULL, prec = "double")
xv <- ncvar_def("longitude", "degrees_east", list(), missval = NULL, prec = "double")
out <- ncvar_add(out, tm)
out <- ncvar_add(out, yv)
out <- ncvar_add(out, xv)
ncvar_put(out, tv, T)
ncvar_put(out, sv, S)
ncvar_put(out, tm, juld)
ncvar_put(out, yv, plat)
ncvar_put(out, xv, plon)
ncatt_put(out, "pressure", "standard_name", "sea_water_pressure")
ncatt_put(out, "pressure", "axis", "Z")
ncatt_put(out, "pressure", "positive", "down")
ncatt_put(out, "temperature", "standard_name", "sea_water_temperature")
ncatt_put(out, "salinity", "standard_name", "sea_water_practical_salinity")
ncatt_put(out, "time", "standard_name", "time")
ncatt_put(out, "latitude", "standard_name", "latitude")
ncatt_put(out, "longitude", "standard_name", "longitude")
ncatt_put(out, 0, "Conventions", "CF-1.14, ACDD-1.3")
ncatt_put(out, 0, "featureType", "profile")
ncatt_put(out, "temperature", "coordinates", "time latitude longitude")
ncatt_put(out, "salinity", "coordinates", "time latitude longitude")
ncatt_put(out, 0, "title", sprintf("Argo float %s, cycle %d, primary profile, adjusted values", platform, cycle))
ncatt_put(out, 0, "summary", paste("Adjusted pressure, temperature, and practical salinity from the first profile",
                                  "in the Argo file, keeping levels where all three are present and flagged 1 (good)."))
ncatt_put(out, 0, "keywords", "Oceans > Ocean Temperature > Water Temperature; Oceans > Salinity/Density > Salinity")
ncatt_put(out, 0, "source", sprintf("Argo GDAC, aoml/%s/profiles/D%s_%d.nc, delayed mode", platform, platform, cycle))
nc_close(out)

f <- nc_open(path61)
Pb <- ncvar_get(f, "pressure")
Tb <- ncvar_get(f, "temperature")
Sb <- ncvar_get(f, "salinity")
cat("  levels:", length(Pb), "\n")
cat("  largest difference after reading back:", max(abs(Pb - P), abs(Tb - T), abs(Sb - S)), "\n")
cat("  pressure strictly increasing:", all(diff(Pb) > 0), "\n")
k <- which.min(abs(Pb - 1000))
cat(sprintf("  level nearest 1000 dbar: %.2f dbar, %.3f degrees C, salinity %.3f\n", Pb[k], Tb[k], Sb[k]))
when <- as.POSIXct("1950-01-01", tz = "UTC") + ncvar_get(f, "time") * 86400
cat(sprintf("  time %s UTC, position %.3f N, %.3f E\n", fmt_utc(when),
            ncvar_get(f, "latitude"), ncvar_get(f, "longitude")))
nc_close(f)
cat("  file size in bytes (depends on the library and settings):", file.size(path61), "\n")

cat("Exercise 6.2: the block average trap\n")
n <- dep$dim$row$len
sfill <- att(dep, "salinity", "_FillValue")
for (size in c(100000, 250000)) {
  total <- 0
  count <- 0
  means <- c()
  for (start in seq(1, n, by = size)) {
    len <- min(size, n - start + 1)
    salt <- ncvar_get(dep, "salinity", start = start, count = len, raw_datavals = TRUE)
    flag <- ncvar_get(dep, "salinity_qartod_summary_flag", start = start, count = len)
    x <- salt[!is.na(salt) & salt != sfill & !is.na(flag) & flag == 1]
    total <- total + sum(x)
    count <- count + length(x)
    means <- c(means, mean(x))
  }
  cat(sprintf("  blocks of %d: %d blocks, %d good values, running total mean %.5f, mean of block means %.5f\n",
              size, length(means), count, total / count, mean(means)))
}
salt <- ncvar_get(dep, "salinity", raw_datavals = TRUE)
flag <- ncvar_get(dep, "salinity_qartod_summary_flag")
cat(sprintf("  read all at once: %.5f\n", mean(salt[!is.na(salt) & salt != sfill & !is.na(flag) & flag == 1])))
nc_close(dep)

# ---------------------------------------------------------------- Part 7
files <- sort(list.files(WEEK, pattern = "^oisst-avhrr-v02r01\\.2026060[1-7]\\.nc$", full.names = TRUE))
cat("Exercise 7.1: do the daily files agree?\n")
cat("  files:", length(files), "\n")
describe <- function(path) {
  d <- nc_open(path)
  on.exit(nc_close(d))
  coords <- names(Filter(function(x) isTRUE(x$create_dimvar), d$dim))
  vars <- list()
  for (v in names(d$var)) vars[[v]] <- list(dims = vapply(d$var[[v]]$dim, function(x) x$name, ""),
                                           atts = ncatt_get(d, v))
  for (v in coords) vars[[v]] <- list(atts = ncatt_get(d, v))
  list(dims = vapply(d$dim, function(x) x$len, 0), vars = vars,
       lat = ncvar_get(d, "lat"), lon = ncvar_get(d, "lon"),
       glob = ncatt_get(d, 0), time = ncvar_get(d, "time"), tunits = att(d, "time", "units"))
}
info <- lapply(files, describe)
ref <- info[[1]]
differ_meta <- sum(!vapply(info, function(x) isTRUE(all.equal(
  list(x$dims, x$vars, x$lat, x$lon), list(ref$dims, ref$vars, ref$lat, ref$lon),
  check.attributes = FALSE)), TRUE))
glob_names <- unique(unlist(lapply(info, function(x) names(x$glob))))
differ_glob <- glob_names[!vapply(glob_names, function(a) all(vapply(info, function(x)
  !is.null(x$glob[[a]]) && !is.null(ref$glob[[a]]) && identical(x$glob[[a]], ref$glob[[a]]), TRUE)), TRUE)]
cat("  files whose dimensions, variable attributes, or coordinates differ from the first:", differ_meta, "\n")
cat("  global attributes that differ between files:", paste(sort(differ_glob), collapse = ", "), "\n")
times <- vapply(info, function(x) x$time, 0)
cat("  time units:", ref$tunits, "\n")
cat("  time values:", paste(sprintf("%.0f", times), collapse = ", "), "\n")
cat("  one day apart and in order:", all(diff(times) == 1), "\n")

cat("Exercise 7.2: a weekly mean map\n")
lat <- ref$lat
lon <- ref$lon
cube <- array(NA_real_, c(length(lon), length(lat), length(files)))
for (k in seq_along(files)) {
  d <- nc_open(files[k])
  cube[, , k] <- ncvar_get(d, "sst")
  nc_close(d)
}
weekly <- apply(cube, c(1, 2), mean, na.rm = TRUE)
vd <- apply(!is.na(cube), c(1, 2), sum)
cat("  global cells by number of valid days, 0 to 7:",
    paste(table(factor(vd, levels = 0:7)), collapse = " "), "\n")
w <- matrix(cos(lat * pi / 180), nrow = length(lon), ncol = length(lat), byrow = TRUE)
valid <- !is.na(weekly)
cat(sprintf("  weekly global mean, unweighted: %.2f\n", mean(weekly, na.rm = TRUE)))
cat(sprintf("  weekly global mean, weighted by cos(latitude): %.2f\n",
            sum(weekly[valid] * w[valid]) / sum(w[valid])))
ilat <- which(lat >= 30 & lat <= 45)
ilon <- which(lon >= 280 & lon <= 300)
wbox <- weekly[ilon, ilat]
cat(sprintf("  weekly mean in the box 30 to 45 N, 280 to 300 E: %.2f\n", mean(wbox, na.rm = TRUE)))
change <- cube[, , length(files)] - cube[, , 1]
cbox <- change[ilon, ilat]
cat(sprintf("  change from 1 to 7 June in the box: mean %+.2f, min %+.2f, max %+.2f\n",
            mean(cbox, na.rm = TRUE), min(cbox, na.rm = TRUE), max(cbox, na.rm = TRUE)))
cat(sprintf("  box cells that warmed: %d of %d\n", sum(cbox > 0, na.rm = TRUE), sum(!is.na(cbox))))

png(file.path(OUT, "exercise_7_2_r.png"), width = 840, height = 540, res = 120)
filled.contour(lon[ilon] - 360, lat[ilat], wbox,
               xlab = "Longitude (degrees east)", ylab = "Latitude (degrees north)",
               key.title = title("deg C"))
invisible(dev.off())
cat("plots saved in ../output\n")
