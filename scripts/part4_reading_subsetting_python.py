# Part 4: reading, subsetting, and missing data (Python)
# Run from the scripts folder: python part4_reading_subsetting_python.py
from pathlib import Path
import numpy as np
import netCDF4

DATA = Path(__file__).resolve().parent.parent / "data"

def read_raw(nc, name):
    """Read stored values without automatic masking or unpacking."""
    v = nc.variables[name]
    v.set_auto_maskandscale(False)
    return v[:]

def is_fill(values, fill):
    return np.isclose(values, fill, rtol=1e-6)

# --- Blue Hen: one profile, 428 rows.
bh = netCDF4.Dataset(DATA / "bluehen_profile.nc")
depth = read_raw(bh, "depth")
temp = read_raw(bh, "temperature")
salt = read_raw(bh, "salinity")
flag = bh.variables["salinity_qartod_summary_flag"][:]
sfill = float(bh.variables["salinity"]._FillValue)
tfill = float(bh.variables["temperature"]._FillValue)
zfill = float(bh.variables["depth"]._FillValue)
print("Blue Hen profile:", len(depth), "rows")

# The failed salinity reading has flag 4.
bad = np.where(~is_fill(salt, sfill) & (flag == 4))[0]
for k in bad:
    when = netCDF4.num2date(bh.variables["time"][k], bh.variables["time"].units)
    print(f"  row {k + 1}: profile midpoint {when:%Y-%m-%dT%H:%M:%S}Z  depth {depth[k]:.2f} m  "
          f"salinity {salt[k]:.2f}  flag {flag[k]}")

# Keep rows with data, a good salinity flag (1), and depth at or below 0 m.
keep = (~is_fill(salt, sfill) & ~is_fill(temp, tfill) & ~is_fill(depth, zfill)
        & (flag == 1) & (depth >= 0))
print(f"  kept {int(keep.sum())} of {len(depth)} rows")
print(f"  salinity kept: {salt[keep].min():.2f} to {salt[keep].max():.2f}")
print(f"  temperature kept: {temp[keep].min():.2f} to {temp[keep].max():.2f}")
bh.close()

# --- OISST: subset by coordinate values, not by index.
nc = netCDF4.Dataset(DATA / "oisst_20260601.nc")
lat = nc.variables["lat"][:]
lon = nc.variables["lon"][:]
ilat = np.where((lat >= 30) & (lat <= 45))[0]
ilon = np.where((lon >= 280) & (lon <= 300))[0]
# Read only the slab we need: first time, first depth, selected rows and columns.
sub = nc.variables["sst"][0, 0, ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
print("OISST subset")
print(f"  latitude {lat[ilat[0]]:.3f} to {lat[ilat[-1]]:.3f}, "
      f"longitude {lon[ilon[0]]:.3f} to {lon[ilon[-1]]:.3f}")
print("  shape (lat, lon):", (sub.shape[0], sub.shape[1]))
print("  missing cells:", int(np.ma.count_masked(sub)))
print(f"  sst: min {sub.min():.2f}, mean {sub.mean():.2f}, max {sub.max():.2f} degrees C")

# One grid cell by coordinate value.
i = int(np.argmin(np.abs(lat - 35.125)))
j = int(np.argmin(np.abs(lon - 285.125)))
print(f"  cell at {lat[i]:.3f} N, {lon[j]:.3f} E: {float(nc.variables['sst'][0, 0, i, j]):.2f}")
nc.close()
