# Part 4: plots of the Blue Hen profile and the OISST subset (Python)
# Run from the scripts folder: python part4_plots_python.py
# Writes ../output/bluehen_profile_python.png and ../output/oisst_subset_python.png
from pathlib import Path
import numpy as np
import netCDF4
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"
OUT = HERE.parent / "output"

# --- Blue Hen: salinity against depth, colored by the salinity summary flag.
bh = netCDF4.Dataset(DATA / "bluehen_profile.nc")

def read_raw(name):
    v = bh.variables[name]
    v.set_auto_maskandscale(False)
    return v[:]

depth = read_raw("depth")
salt = read_raw("salinity")
flag = bh.variables["salinity_qartod_summary_flag"][:]
fill = bh.variables["salinity"]._FillValue
bh.close()
ok = (salt != fill) & (depth != fill)
good = ok & (flag == 1)
bad = ok & (flag != 1)

fig, ax = plt.subplots(figsize=(5, 6))
ax.plot(salt[good], depth[good], ".", label="good (1)")
ax.plot(salt[bad], depth[bad], "rx", markersize=9, label="suspect or failed")
ax.invert_yaxis()
ax.set_xlabel("Practical salinity")
ax.set_ylabel("Depth (m)")
ax.set_title("Blue Hen profile, 21 December 2011")
ax.legend()
fig.tight_layout()
fig.savefig(OUT / "bluehen_profile_python.png", dpi=120)
plt.close(fig)
print("profile rows plotted:", int(ok.sum()), " good:", int(good.sum()),
      " suspect or failed:", int(bad.sum()))

# --- OISST: map of the regional subset, with longitude shown from -180 to 180.
nc = netCDF4.Dataset(DATA / "oisst_20260601.nc")
lat = nc.variables["lat"][:]
lon = nc.variables["lon"][:]
ilat = np.where((lat >= 30) & (lat <= 45))[0]
ilon = np.where((lon >= 280) & (lon <= 300))[0]
sub = nc.variables["sst"][0, 0, ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
nc.close()

fig, ax = plt.subplots(figsize=(6.5, 5))
im = ax.pcolormesh(lon[ilon] - 360, lat[ilat], sub, shading="nearest", cmap="turbo")
fig.colorbar(im, ax=ax, label="Sea surface temperature (degrees C)")
ax.set_xlabel("Longitude (degrees east)")
ax.set_ylabel("Latitude (degrees north)")
ax.set_title("OISST, 1 June 2026")
fig.tight_layout()
fig.savefig(OUT / "oisst_subset_python.png", dpi=120)
plt.close(fig)
print("map cells:", sub.size, " valid:", int(sub.count()))
