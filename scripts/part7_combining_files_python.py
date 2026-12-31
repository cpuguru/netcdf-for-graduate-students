# Part 7: combining files and time series (Python)
# Run from the scripts folder: python part7_combining_files_python.py
from pathlib import Path
import numpy as np
import netCDF4
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent.parent
DATA = HERE / "data"
OUT = HERE / "output"
OUT.mkdir(exist_ok=True)
files = sorted(DATA.glob("oisst-avhrr-v02r01.2026060[1-7].nc"))
print("files:", len(files))

# --- Check that the files agree before combining them.
def signature(nc):
    """The metadata and coordinates that must match across files."""
    sig = {"format": nc.data_model}
    sig["dimensions"] = {d: len(nc.dimensions[d]) for d in nc.dimensions}
    sig["variables"] = list(nc.variables)
    for name in nc.variables:
        v = nc.variables[name]
        sig[name] = (v.dimensions, v.dtype.str,
                     {a: v.getncattr(a) for a in v.ncattrs()})
    for name in ["lat", "lon", "zlev"]:
        sig[name + " values"] = nc.variables[name][:]
    sig["time units"] = nc.variables["time"].units
    sig["calendar"] = getattr(nc.variables["time"], "calendar", "standard")
    return sig

def same(a, b):
    if isinstance(a, dict):
        return a.keys() == b.keys() and all(same(a[k], b[k]) for k in a)
    if isinstance(a, np.ndarray):
        return np.array_equal(a, b)
    if isinstance(a, tuple):
        return len(a) == len(b) and all(same(x, y) for x, y in zip(a, b))
    return a == b

with netCDF4.Dataset(files[0]) as ref:
    ref_sig = signature(ref)
    lat = ref.variables["lat"][:]
    lon = ref.variables["lon"][:]
    tunits = ref.variables["time"].units

problems = 0
times = []
for f in files:
    with netCDF4.Dataset(f) as nc:
        if not same(signature(nc), ref_sig):
            problems += 1
            print("  metadata or grid differs:", f.name)
        times.append(float(nc.variables["time"][0]))
print("files whose metadata or grid differs from the first file:", problems)

times = np.array(times)
dates = netCDF4.num2date(times, tunits)
steps = np.diff(times)
print("time values:", ", ".join(f"{t:.0f}" for t in times))
print(f"first day: {dates[0]:%Y-%m-%d %H:%M}, last day: {dates[-1]:%Y-%m-%d %H:%M}")
print("days in order, one day apart:", bool(np.all(steps == 1)))
if len(files) != 7 or problems or not np.array_equal(np.asarray(times), np.arange(17683, 17690)):
    raise ValueError("These files are not the expected week of 1 to 7 June 2026")

# --- Combine the daily fields along time.
cube = np.ma.masked_all((len(files), len(lat), len(lon)))
for k, f in enumerate(files):
    with netCDF4.Dataset(f) as nc:
        cube[k] = nc.variables["sst"][0, 0, :, :]
print("combined shape (time, lat, lon):", cube.shape)

# --- Daily mean in the Part 4 box, 30 to 45 N and 280 to 300 E.
ilat = np.where((lat >= 30) & (lat <= 45))[0]
ilon = np.where((lon >= 280) & (lon <= 300))[0]
box = cube[:, ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
print("box shape (lat, lon):", box.shape[1:])
print("date        valid cells  mean sst")
daily = []
for k in range(len(files)):
    daily.append(float(box[k].mean()))
    print(f"{dates[k]:%Y-%m-%d}  {int(box[k].count()):11d}  {daily[-1]:8.2f}")
daily = np.array(daily)
print(f"change from first to last day: {daily[-1] - daily[0]:+.2f}")
print(f"mean of the daily means: {daily.mean():.2f}")

# --- Weekly mean at each cell, and the number of valid days.
valid_days = cube.count(axis=0)
weekly = cube.mean(axis=0)
counts = np.bincount(valid_days.ravel(), minlength=8)
print("global cells by number of valid days, 0 to 7:", " ".join(str(c) for c in counts))

def area_weighted_mean(field, lat):
    w = np.cos(np.deg2rad(lat))[:, None] * np.ones((1, field.shape[1]))
    valid = ~np.ma.getmaskarray(field)
    return float((field.filled(0) * w * valid).sum() / (w * valid).sum())

print(f"weekly mean of the global field, weighted by cos(latitude): {area_weighted_mean(weekly, lat):.2f}")
wbox = weekly[ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
print(f"weekly mean in the box: {float(wbox.mean()):.2f}")

# --- Write the combined week to one file.
out_path = OUT / "oisst_week_python.nc"
with netCDF4.Dataset(out_path, "w", format="NETCDF4") as nc:
    nc.createDimension("time", None)
    nc.createDimension("lat", len(lat))
    nc.createDimension("lon", len(lon))
    t = nc.createVariable("time", "f8", ("time",))
    t.units = tunits
    t.standard_name = "time"
    t.long_name = "Center time of the day"
    la = nc.createVariable("lat", "f4", ("lat",))
    la.units = "degrees_north"
    la.standard_name = "latitude"
    lo = nc.createVariable("lon", "f4", ("lon",))
    lo.units = "degrees_east"
    lo.standard_name = "longitude"
    v = nc.createVariable("sst", "f4", ("time", "lat", "lon"),
                          fill_value=np.float32(-999.0), zlib=True, complevel=4, shuffle=False)
    v.units = "degree_C"
    v.standard_name = "sea_surface_temperature"
    v.long_name = "Daily sea surface temperature"
    m = nc.createVariable("mean_sst", "f4", ("lat", "lon"),
                          fill_value=np.float32(-999.0), zlib=True, complevel=4, shuffle=False)
    m.units = "degree_C"
    m.standard_name = "sea_surface_temperature"
    m.long_name = "Mean sea surface temperature over the seven days"
    m.cell_methods = "time: mean"
    n = nc.createVariable("valid_days", "i4", ("lat", "lon"), zlib=True, complevel=4, shuffle=False)
    n.units = "1"
    n.long_name = "Number of days with a valid sea surface temperature"
    t[:] = times
    la[:] = lat
    lo[:] = lon
    v[:] = cube.filled(-999.0)
    m[:] = weekly.filled(-999.0)
    n[:] = valid_days
    nc.Conventions = "CF-1.14, ACDD-1.3"
    nc.title = "NOAA OISST v2.1 sea surface temperature, 1 to 7 June 2026, combined daily files"
    nc.source = "NOAA OISST Version 2.1, AVHRR only, daily files for 1 to 7 June 2026"

with netCDF4.Dataset(out_path) as nc:
    back = nc.variables["sst"][:]
    print("read back shape (time, lat, lon):", back.shape)
    print("read back matches the combined data:",
          bool(np.array_equal(np.ma.getmaskarray(back), np.ma.getmaskarray(cube))
               and np.allclose(back.compressed(), cube.compressed(), atol=1e-5)))

# --- Plot the daily mean in the box.
fig, ax = plt.subplots()
days = [d.day for d in dates]
ax.plot(days, daily, "o-")
ax.set_xlabel("Day of June 2026")
ax.set_ylabel("Mean SST in the box (degrees C)")
ax.set_title("OISST, 30 to 45 N, 80 to 60 W")
fig.autofmt_xdate()
fig.savefig(OUT / "oisst_week_box_python.png", dpi=120, bbox_inches="tight")
print("plot saved: oisst_week_box_python.png")
