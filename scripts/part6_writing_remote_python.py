# Part 6: writing netCDF files, compression, chunking, remote access,
# and reading a file in pieces (Python).
# Run from the scripts folder: python part6_writing_remote_python.py
from pathlib import Path
import numpy as np
import netCDF4

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"
OUT = HERE.parent / "output"
OUT.mkdir(exist_ok=True)

# --- 1. Build a regional subset of OISST to write out.
src = netCDF4.Dataset(DATA / "oisst_20260601.nc")
lat = src.variables["lat"][:]
lon = src.variables["lon"][:]
ilat = np.where((lat >= 30) & (lat <= 45))[0]
ilon = np.where((lon >= 280) & (lon <= 300))[0]
sst = src.variables["sst"][0, 0, ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]  # decoded, masked
lat_sub = lat[ilat]
lon_sub = lon[ilon]
time_days = float(src.variables["time"][0])
src.close()


def write_subset(path, fmt, complevel=None, chunksizes=None):
    with netCDF4.Dataset(path, "w", format=fmt) as nc:
        nc.createDimension("time", None)          # unlimited, so days can be appended
        nc.createDimension("lat", len(lat_sub))
        nc.createDimension("lon", len(lon_sub))
        t = nc.createVariable("time", "f8", ("time",))
        t.standard_name = "time"
        t.units = "days since 1978-01-01 12:00:00"
        t.calendar = "standard"
        t.axis = "T"
        la = nc.createVariable("lat", "f4", ("lat",))
        la.standard_name = "latitude"
        la.units = "degrees_north"
        la.axis = "Y"
        lo = nc.createVariable("lon", "f4", ("lon",))
        lo.standard_name = "longitude"
        lo.units = "degrees_east"
        lo.axis = "X"
        opts = {}
        if complevel:
            opts = dict(zlib=True, complevel=complevel, shuffle=False)  # ncdf4 in R leaves shuffle off
        if chunksizes:
            opts["chunksizes"] = chunksizes
        v = nc.createVariable("sst", "f4", ("time", "lat", "lon"),
                              fill_value=np.float32(-999.0), **opts)
        v.standard_name = "sea_surface_temperature"
        v.long_name = "Daily sea surface temperature"
        v.units = "degree_C"
        v.coordinates = "time lat lon"
        t[0] = time_days
        la[:] = lat_sub
        lo[:] = lon_sub
        v[0, :, :] = sst.filled(-999.0)
        # Global attributes for discovery, following ACDD.
        nc.Conventions = "CF-1.14, ACDD-1.3"
        nc.title = "NOAA OISST v2.1 sea surface temperature, 1 June 2026, western North Atlantic subset"
        nc.keywords = "Oceans > Ocean Temperature > Sea Surface Temperature"
        nc.summary = ("Subset of the NOAA 1/4 degree daily OISST analysis for 1 June 2026, "
                      "30 to 45 N and 280 to 300 E, written for the OceanBytes netCDF series.")
        nc.source = "NOAA/NCEI OISST v2.1 AVHRR only, oisst-avhrr-v02r01.20260601.nc"
        nc.history = "Subset written from the NCEI daily file; missing land cells stored as -999."
        nc.geospatial_lat_min = float(lat_sub.min())
        nc.geospatial_lat_max = float(lat_sub.max())
        nc.geospatial_lon_min = float(lon_sub.min())
        nc.geospatial_lon_max = float(lon_sub.max())


files = {
    "classic, no compression": ("oisst_subset_classic.nc", "NETCDF3_CLASSIC", None, None),
    "netCDF-4, no compression": ("oisst_subset_netcdf4.nc", "NETCDF4", None, None),
    "netCDF-4, compressed": ("oisst_subset_compressed.nc", "NETCDF4", 4, None),
    "netCDF-4, compressed, 10 x 10 chunks": ("oisst_subset_chunked.nc", "NETCDF4", 4, (1, 10, 10)),
}
print("Writing the regional subset")
for label, (name, fmt, level, chunks) in files.items():
    write_subset(OUT / name, fmt, level, chunks)
    print(f"  {label}: {name}, {(OUT / name).stat().st_size} bytes")

# The compressed netCDF-4 subset is larger than the classic subset, but that
# comparison changes both the format and the compression. The netCDF-4 file
# without compression shows the overhead of the format on its own.
# Repeat with the full global field, 720 x 1440 cells.
src = netCDF4.Dataset(DATA / "oisst_20260601.nc")
glob = src.variables["sst"][0, 0, :, :]
glat = src.variables["lat"][:]
glon = src.variables["lon"][:]
src.close()
print("Writing the full global field")
for label, fmt, level in [("classic, no compression", "NETCDF3_CLASSIC", None),
                          ("netCDF-4, compression level 4", "NETCDF4", 4)]:
    path = OUT / ("oisst_global_" + ("classic" if level is None else "compressed") + ".nc")
    with netCDF4.Dataset(path, "w", format=fmt) as nc:
        nc.createDimension("lat", glob.shape[0])
        nc.createDimension("lon", glob.shape[1])
        la = nc.createVariable("lat", "f8", ("lat",))
        la.units = "degrees_north"
        lo = nc.createVariable("lon", "f8", ("lon",))
        lo.units = "degrees_east"
        opts = dict(zlib=True, complevel=level, shuffle=False) if level else {}
        v = nc.createVariable("sst", "f4", ("lat", "lon"), fill_value=np.float32(-999.0), **opts)
        v.units = "degree_C"
        la[:] = glat
        lo[:] = glon
        v[:, :] = glob.filled(-999.0)
    print(f"  {label}: {path.name}, {path.stat().st_size} bytes")

# Read the written file back and check it against the source subset.
chk = netCDF4.Dataset(OUT / "oisst_subset_compressed.nc")
back = chk.variables["sst"][0, :, :]
same = np.array_equal(back.mask, sst.mask) and np.allclose(back.compressed(), sst.compressed())
print("  read back matches the source subset:", same)
print("  chunking of sst:", chk.variables["sst"].chunking(),
      " zlib:", chk.variables["sst"].filters()["zlib"])
chk.close()

# --- 2. Remote access: one profile from the IOOS Glider DAC through ERDDAP.
url = ("https://gliders.ioos.us/erddap/tabledap/ud_134-20111221T2030-delayed.nc"
       "?time,depth,temperature,salinity,salinity_qartod_summary_flag&profile_id=1324502805")
from urllib.request import urlretrieve
remote_file = OUT / "bluehen_profile_remote_python.nc"
urlretrieve(url, remote_file)          # ERDDAP sends the subset as a netCDF file
remote = netCDF4.Dataset(remote_file)
salt = remote.variables["salinity"]
salt.set_auto_maskandscale(False)
s = salt[:]
flag = remote.variables["salinity_qartod_summary_flag"][:]
print("Remote Blue Hen profile from ERDDAP")
print("  rows:", len(s), " salinity fill rows:", int((s == salt._FillValue).sum()),
      " rows with salinity flag 4:", int((flag == 4).sum()))
remote.close()

# --- 3. Larger than memory: read the Blue Hen deployment in blocks of rows.
dep = netCDF4.Dataset(DATA / "bluehen_deployment_subset.nc")
n = dep.dimensions["row"].size
block = 100000
total = 0.0
count = 0
for start in range(0, n, block):
    stop = min(start + block, n)
    temp = dep.variables["temperature"][start:stop]
    flag = dep.variables["temperature_qartod_summary_flag"][start:stop]
    values = np.ma.asarray(temp, dtype="f8").filled(np.nan)
    good = np.isfinite(values) & np.ma.filled(flag == 1, False)
    total += float(values[good].sum())
    count += int(good.sum())
if count == 0:
    raise SystemExit("No good temperature rows")
print("Blue Hen deployment read in blocks of", block, "rows")
print(f"  rows: {n}, good temperature rows: {count}, mean good temperature: {total / count:.4f}")

# The block mean gives every good reading the same weight. Average each profile
# first to give every profile the same weight.
pid = dep.variables["profile_id"][:]
temp = dep.variables["temperature"][:]
flag = dep.variables["temperature_qartod_summary_flag"][:]
values = np.ma.asarray(temp, dtype="f8").filled(np.nan)
good = np.isfinite(values) & np.ma.filled(flag == 1, False)
starts = np.r_[0, np.flatnonzero(np.diff(pid) != 0) + 1]
ends = np.r_[starts[1:], len(pid)]
means = [values[s:e][good[s:e]].mean() for s, e in zip(starts, ends) if good[s:e].any()]
counts = [int(good[s:e].sum()) for s, e in zip(starts, ends) if good[s:e].any()]
print(f"  mean of profile means: {np.mean(means):.4f}")
print(f"  good readings per profile: {min(counts)} to {max(counts)}")
dep.close()
