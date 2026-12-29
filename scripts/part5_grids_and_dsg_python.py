# Part 5: gridded data and discrete sampling geometries (Python)
# Run from the scripts folder: python part5_grids_and_dsg_python.py
from pathlib import Path
import numpy as np
import netCDF4

DATA = Path(__file__).resolve().parent.parent / "data"

def area_weighted_mean(field, lat):
    """Mean of a (lat, lon) field weighted by cos(latitude), skipping missing cells."""
    w = np.cos(np.deg2rad(lat))[:, None] * np.ones((1, field.shape[1]))
    valid = ~np.ma.getmaskarray(field)
    return float((field.filled(0) * w * valid).sum() / (w * valid).sum())

# --- Gridded: NOAA OISST, one day on a 0.25 degree grid.
nc = netCDF4.Dataset(DATA / "oisst_20260601.nc")
lat = nc.variables["lat"][:]
lon = nc.variables["lon"][:]
sst = nc.variables["sst"][0, 0, :, :]          # (lat, lon)
print("OISST grid:", len(lat), "latitudes x", len(lon), "longitudes")
print(f"  global mean, unweighted: {float(sst.mean()):.2f}")
print(f"  global mean, weighted by cos(latitude): {area_weighted_mean(sst, lat):.2f}")
ilat = np.where((lat >= 30) & (lat <= 45))[0]
ilon = np.where((lon >= 280) & (lon <= 300))[0]
sub = sst[np.ix_(ilat, ilon)]
print(f"  regional mean, unweighted: {float(sub.mean()):.2f}")
print(f"  regional mean, weighted by cos(latitude): {area_weighted_mean(sub, lat[ilat]):.2f}")
# Mean along longitude for one latitude band.
i = int(np.argmin(np.abs(lat - 35.125)))
print(f"  mean along {lat[i]:.3f} N: {float(sst[i, :].mean()):.2f}")
nc.close()

# --- TrajectoryProfile: Blue Hen deployment stored as one long row dimension.
bh = netCDF4.Dataset(DATA / "bluehen_deployment_subset.nc")
print("Blue Hen deployment")
print("  featureType:", bh.featureType)
pid = bh.variables["profile_id"][:]
depth = bh.variables["depth"][:]
temp = bh.variables["temperature"][:]
tflag = bh.variables["temperature_qartod_summary_flag"][:]
profiles = np.unique(pid)
print("  rows:", len(pid), " profiles:", len(profiles))
# Rows of each profile are stored together, so a profile is a slice of rows.
starts = np.r_[0, np.where(np.diff(pid) != 0)[0] + 1]
ends = np.r_[starts[1:], len(pid)]
print("  contiguous blocks of rows:", len(starts))
# Match the profile id at the start of each block, so the index follows file order.
k, = np.flatnonzero(pid[starts] == 1324502805)
rows = slice(starts[k], ends[k])
print(f"  profile 1324502805: rows {starts[k] + 1} to {ends[k]}, {ends[k] - starts[k]} rows")
good = ~np.ma.getmaskarray(temp[rows]) & (tflag[rows] == 1)
print(f"  good temperature rows in that profile: {int(good.sum())}")
# Deepest good temperature in each profile, then the median over profiles.
deepest = []
for s, e in zip(starts, ends):
    ok = ~np.ma.getmaskarray(temp[s:e]) & (tflag[s:e] == 1) & ~np.ma.getmaskarray(depth[s:e])
    if ok.any():
        deepest.append(float(depth[s:e][ok].max()))
print(f"  profiles with good temperature: {len(deepest)}")
print(f"  median deepest good temperature depth: {np.median(deepest):.2f} m")
bh.close()

# --- Profiles: one Argo file holding two profiles of the same cycle.
ar = netCDF4.Dataset(DATA / "argo_D1902311_113.nc")
print("Argo float", str(netCDF4.chartostring(ar.variables["PLATFORM_NUMBER"][0])).strip(),
      "cycle", int(ar.variables["CYCLE_NUMBER"][0]))
print("  featureType:", ar.featureType)
when = netCDF4.num2date(ar.variables["JULD"][0], ar.variables["JULD"].units)
print(f"  time: {when:%Y-%m-%d %H:%M:%S} UTC, position {ar.variables['LATITUDE'][0]:.3f} N, "
      f"{ar.variables['LONGITUDE'][0]:.3f} E")
for p in range(ar.dimensions["N_PROF"].size):
    scheme = str(netCDF4.chartostring(ar.variables["VERTICAL_SAMPLING_SCHEME"][p]))
    pres = ar.variables["PRES_ADJUSTED"][p, :]
    temp = ar.variables["TEMP_ADJUSTED"][p, :]
    psal = ar.variables["PSAL_ADJUSTED"][p, :]
    qc = [str(netCDF4.chartostring(ar.variables[v][p, :])) for v in
          ("PRES_ADJUSTED_QC", "TEMP_ADJUSTED_QC", "PSAL_ADJUSTED_QC")]
    good = (~np.ma.getmaskarray(pres) & ~np.ma.getmaskarray(temp) & ~np.ma.getmaskarray(psal)
            & np.array([c == "1" for c in qc[0]]) & np.array([c == "1" for c in qc[1]])
            & np.array([c == "1" for c in qc[2]]))
    mode = ar.variables["DATA_MODE"][p].tobytes().decode()
    print(f"  profile {p + 1}: {scheme.split(':')[0]}, data mode {mode}")
    print(f"    good levels: {int(good.sum())} of {pres.size}, "
          f"pressure {pres[good].min():.2f} to {pres[good].max():.2f} dbar")
    print(f"    temperature {temp[good].min():.2f} to {temp[good].max():.2f}, "
          f"salinity {psal[good].min():.2f} to {psal[good].max():.2f}")
ar.close()
