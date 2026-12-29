# Part 2: the netCDF data model (R)
# Dimensions, variables, attributes, dimension order, and groups.
# Run from the scripts folder: Rscript part2_data_model_r.R
# The groups example is read from output/groups_demo.nc, which the Python
# script writes, so that the same file is read in both languages. ncdf4 can
# also create groups: a slash in a variable or dimension name puts it in a group.
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
HERE <- if (length(script)) dirname(normalizePath(script)) else "."
DATA <- file.path(HERE, "..", "data")

nc <- nc_open(file.path(DATA, "oisst_20260601.nc"))
sst <- nc$var$sst
# ncdf4 lists a variable's dimensions in reverse file order.
r_order <- vapply(sst$dim, function(d) d$name, "")
cat("OISST variable sst\n")
cat("Dimensions in file order:", paste(rev(r_order), collapse = ", "), "\n")
cat("Shape in R:", paste(sst$varsize, collapse = ", "), "\n")
cat("Stored data type:", sst$prec, "\n")
for (att in c("units", "long_name", "_FillValue", "scale_factor", "add_offset")) {
  value <- ncatt_get(nc, "sst", att)$value
  if (att %in% c("scale_factor", "add_offset")) value <- sprintf("%.2f", value)
  cat("  ", att, ": ", value, "\n", sep = "")
}
cat("Global attributes:", nc$natts, "\n")
nc_close(nc)

demo <- file.path(HERE, "..", "output", "groups_demo.nc")
if (!file.exists(demo)) stop("Run part2_data_model_python.py first to create output/groups_demo.nc")
g <- nc_open(demo)
# ncdf4 names variables in groups by their path, such as "nav/latitude".
paths <- names(g$var)
cat("\n")
groups <- unique(dirname(paths)[dirname(paths) != "."])
cat("Group paths that hold variables:", paste(groups, collapse = ", "), "\n")
cat("Variable paths:", paste(paths, collapse = ", "), "\n")
cat("nav/latitude:", paste(format(ncvar_get(g, "nav/latitude"), nsmall = 1), collapse = ", "), "\n")
cat("nav/qc/latitude_flag:", paste(ncvar_get(g, "nav/qc/latitude_flag"), collapse = ", "), "\n")
nc_close(g)

# ncdf4 creates groups when a variable name contains the group path.
by_r <- file.path(HERE, "..", "output", "groups_by_r.nc")
v <- ncvar_def("nav/qc/latitude_flag", "1", list(ncdim_def("nav/fix", "1", 1:4)),
               missval = -1, prec = "integer")
h <- nc_create(by_r, v)
ncvar_put(h, v, c(1, 1, 2, 1))
nc_close(h)
h <- nc_open(by_r)
cat("\nGroup created by this script\n")
cat("  variable paths:", paste(names(h$var), collapse = ", "), "\n")
cat("  nav/qc/latitude_flag:", paste(ncvar_get(h, "nav/qc/latitude_flag"), collapse = ", "), "\n")
nc_close(h)
