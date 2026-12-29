# Part 1: a first look inside two netCDF files (R)
# Run from the scripts folder: Rscript part1_first_look_r.R
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
DATA <- if (length(script)) file.path(dirname(normalizePath(script)), "..", "data") else file.path("..", "data")

for (name in c("oisst_20260601.nc", "bluehen_profile.nc")) {
  nc <- nc_open(file.path(DATA, name))
  cat("File:", name, "\n")
  formats <- c(NC_FORMAT_NETCDF4 = "netCDF-4", NC_FORMAT_CLASSIC = "netCDF classic")
  cat("Format:", formats[[nc$format]], "\n")
  dims <- paste(vapply(nc$dim, function(d) paste0(d$name, "=", d$len), ""), collapse = ", ")
  cat("Dimensions:", dims, "\n")
  # ncdf4 keeps coordinate variables in nc$dim and the other variables in nc$var.
  # A dimension with no coordinate variable (create_dimvar FALSE) is not a variable.
  coords <- names(Filter(function(d) isTRUE(d$create_dimvar), nc$dim))
  vars <- c(coords, names(nc$var))
  cat("Variables:", paste(vars, collapse = ", "), "\n")
  cat("Conventions:", ncatt_get(nc, 0, "Conventions")$value, "\n")
  cat("Title:", ncatt_get(nc, 0, "title")$value, "\n")
  cat("\n")
  nc_close(nc)
}
