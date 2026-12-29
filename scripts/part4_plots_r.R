# Part 4: plots of the Blue Hen profile and the OISST subset (R)
# Run from the scripts folder: Rscript part4_plots_r.R
# Writes ../output/bluehen_profile_r.png and ../output/oisst_subset_r.png
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
HERE <- if (length(script)) dirname(normalizePath(script)) else "."
DATA <- file.path(HERE, "..", "data")
OUT <- file.path(HERE, "..", "output")

# --- Blue Hen: salinity against depth, marked by the salinity summary flag.
bh <- nc_open(file.path(DATA, "bluehen_profile.nc"))
depth <- ncvar_get(bh, "depth")
salt <- ncvar_get(bh, "salinity")
flag <- ncvar_get(bh, "salinity_qartod_summary_flag")
nc_close(bh)
ok <- !is.na(salt) & !is.na(depth)
good <- ok & flag == 1
bad <- ok & flag != 1

png(file.path(OUT, "bluehen_profile_r.png"), width = 600, height = 720, res = 120)
plot(salt[ok], depth[ok], type = "n", ylim = rev(range(depth[ok])),
     xlab = "Practical salinity", ylab = "Depth (m)",
     main = "Blue Hen profile, 21 December 2011")
points(salt[good], depth[good], pch = 16, col = "steelblue")
points(salt[bad], depth[bad], pch = 4, col = "red", cex = 1.5)
legend("bottomright", c("good (1)", "suspect or failed"), pch = c(16, 4),
       col = c("steelblue", "red"))
dev.off()
cat("profile rows plotted:", sum(ok), " good:", sum(good),
    " suspect or failed:", sum(bad), "\n")

# --- OISST: map of the regional subset, with longitude shown from -180 to 180.
nc <- nc_open(file.path(DATA, "oisst_20260601.nc"))
lat <- ncvar_get(nc, "lat")
lon <- ncvar_get(nc, "lon")
ilat <- which(lat >= 30 & lat <= 45)
ilon <- which(lon >= 280 & lon <= 300)
sub <- ncvar_get(nc, "sst", start = c(ilon[1], ilat[1], 1, 1),
                 count = c(length(ilon), length(ilat), 1, 1))   # lon by lat
nc_close(nc)

png(file.path(OUT, "oisst_subset_r.png"), width = 780, height = 600, res = 120)
filled.contour(lon[ilon] - 360, lat[ilat], sub, color.palette = hcl.colors,
               xlab = "Longitude (degrees east)", ylab = "Latitude (degrees north)",
               main = "OISST, 1 June 2026",
               key.title = title(main = "deg C", cex.main = 0.8))
dev.off()
cat("map cells:", length(sub), " valid:", sum(!is.na(sub)), "\n")
