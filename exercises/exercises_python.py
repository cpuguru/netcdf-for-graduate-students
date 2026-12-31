# Solutions to the netCDF series exercises (Python, netCDF4)
# Run from the exercises folder: python exercises_python.py
# The data files are read from ../data.
from pathlib import Path
import numpy as np
import netCDF4
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"
WEEK = HERE.parent / "data"
OUT = HERE.parent / "output"
OUT.mkdir(exist_ok=True)

def raw(var):
    """Stored values, with no masking, scaling, or offset applied."""
    var.set_auto_maskandscale(False)
    return var[:]

def decode_time(values, units):
    return netCDF4.num2date(values, units, only_use_cftime_datetimes=False)

# ---------------------------------------------------------------- Part 1
print("Exercise 1.1: read a header")
with netCDF4.Dataset(DATA / "argo_D1902311_113.nc") as ar:
    print("  format:", ar.data_model)
    print("  dimensions:", len(ar.dimensions), " variables:", len(ar.variables))
    print("  N_PROF:", len(ar.dimensions["N_PROF"]), " N_LEVELS:", len(ar.dimensions["N_LEVELS"]))
    print("  unlimited:", ", ".join(d for d in ar.dimensions if ar.dimensions[d].isunlimited()))
    t = ar.variables["TEMP"]
    print("  TEMP units:", t.units, " dimensions:", ", ".join(t.dimensions))
    print("  Conventions:", ar.Conventions)
    print("  institution:", ar.institution)

print("Exercise 1.2: one profile, one deployment")
with netCDF4.Dataset(DATA / "bluehen_profile.nc") as p, \
        netCDF4.Dataset(DATA / "bluehen_deployment_subset.nc") as d:
    rp, rd = len(p.dimensions["row"]), len(d.dimensions["row"])
    print(f"  profile: rows {rp}, variables {len(p.variables)}")
    print(f"  deployment: rows {rd}, variables {len(d.variables)}")
    only = [v for v in d.variables if v not in p.variables]
    print("  only in the deployment file:", ", ".join(only))
    print("  deployment coverage:", d.time_coverage_start, "to", d.time_coverage_end)
    print(f"  share of the deployment rows in the one profile: {100 * rp / rd:.4f} percent,"
          f" about 1 row in {rd / rp:.0f}")

# ---------------------------------------------------------------- Part 2
print("Exercise 2.1: how big should this file be?")
nc = netCDF4.Dataset(DATA / "oisst_20260601.nc")
cells = int(np.prod(nc.variables["sst"].shape))
print("  cells in sst:", cells)
for name in ["sst", "anom", "err", "ice"]:
    print(f"  {name}: stored as {nc.variables[name].dtype}, dimensions {nc.variables[name].shape}")
print("  four variables as stored, uncompressed:", cells * 2 * 4, "bytes")
print("  four variables as 32 bit floats:", cells * 4 * 4, "bytes")
size = (DATA / "oisst_20260601.nc").stat().st_size
print(f"  file size: {size} bytes, {cells * 8 / size:.2f} times smaller than the stored arrays")

print("Exercise 2.2: the same cell in two languages")
lat = nc.variables["lat"][:]
lon = nc.variables["lon"][:]
sst = nc.variables["sst"]
print(f"  sst[0, 0, 500, 1200]: {lat[500]:.3f} N, {lon[1200]:.3f} E, {float(sst[0, 0, 500, 1200]):.2f} degrees C")
print("  same cell in R, four dimensions: [1201, 501, 1, 1]")
print(f"  latitude and longitude indices not raised by 1: sst[0, 0, 499, 1199] ="
      f" {float(sst[0, 0, 499, 1199]):.2f} degrees C at {lat[499]:.3f} N, {lon[1199]:.3f} E")
try:
    sst[0, 0, 1200, 500]
except IndexError as e:
    print("  swapped latitude and longitude: IndexError:", e)

# ---------------------------------------------------------------- Part 3
print("Exercise 3.1: unpack by hand, then question the units")
i = int(np.flatnonzero(np.isclose(lat, 40.125))[0])
j = int(np.flatnonzero(np.isclose(lon, 290.125))[0])
print(f"  cell: {lat[i]:.3f} N, {lon[j]:.3f} E, Python [0, 0, {i}, {j}], R [{j + 1}, {i + 1}, 1, 1]")
vals = {}
for name in ["sst", "anom", "err"]:
    v = nc.variables[name]
    stored = int(raw(v)[0, 0, i, j])
    scale, offset = float(v.scale_factor), float(v.add_offset)
    v.set_auto_maskandscale(True)
    vals[name] = stored * scale + offset
    print(f"  {name}: stored {stored}, scale {scale:.2f}, offset {offset:.2f},"
          f" unpacked {vals[name]:.2f}, library {float(v[0, 0, i, j]):.2f}")
print(f"  long term average, sst minus anom: {vals['sst'] - vals['anom']:.2f} degrees C")
ice = nc.variables["ice"]
ice_vals = ice[:]
print(f"  ice units '{ice.units}', unpacked range {float(ice_vals.min()):.2f} to {float(ice_vals.max()):.2f}")

print("Exercise 3.2: three clocks")
for label, path, name in [("OISST", "oisst_20260601.nc", "time"),
                          ("Blue Hen", "bluehen_profile.nc", "time"),
                          ("Argo", "argo_D1902311_113.nc", "JULD")]:
    with netCDF4.Dataset(DATA / path) as f:
        v = f.variables[name]
        x = float(v[0])
        print(f"  {label} {name}: {x!r} {v.units} -> {netCDF4.num2date(x, v.units):%Y-%m-%d %H:%M:%S}")
with netCDF4.Dataset(DATA / "argo_D1902311_113.nc") as ar:
    ju, jl = float(ar.variables["JULD"][0]), float(ar.variables["JULD_LOCATION"][0])
    print(f"  position fix minus profile time: {(jl - ju) * 86400:.0f} seconds")
    wrong = netCDF4.num2date(ju, "days since 1970-01-01")
    print(f"  Argo JULD read as days since 1970: {wrong:%Y-%m-%d}, 7305 days later")
with netCDF4.Dataset(DATA / "bluehen_profile.nc") as p:
    tv = p.variables["time"][:]
    print("  distinct Blue Hen time values:", len(np.unique(tv)))
    print("  time comment:", p.variables["time"].comment)

# ---------------------------------------------------------------- Part 4
print("Exercise 4.1: what does your flag rule change?")
with netCDF4.Dataset(DATA / "bluehen_profile.nc") as bh:
    depth = raw(bh.variables["depth"])
    salt = raw(bh.variables["salinity"])
    sfill = bh.variables["salinity"]._FillValue
    zfill = bh.variables["depth"]._FillValue
    flag = bh.variables["salinity_qartod_summary_flag"][:]
upper = (salt != sfill) & (depth != zfill) & (depth >= 0) & (depth <= 10)
rules = {"A: every value present": upper,
         "B: drop flag 4": upper & (flag != 4),
         "C: flag 1 only": upper & (flag == 1)}
stats = {}
for label, ok in rules.items():
    x = salt[ok].astype("f8")
    stats[label[0]] = (len(x), x.mean(), x.std(ddof=1))
    print(f"  {label}: n {len(x)}, mean {x.mean():.3f}, sample sd {x.std(ddof=1):.3f},"
          f" min {x.min():.2f}, max {x.max():.2f}")
print(f"  dropping the failed value changes the mean by {stats['B'][1] - stats['A'][1]:.3f}"
      f" and divides the sd by {stats['A'][2] / stats['B'][2]:.1f}")
print(f"  also dropping the suspect value changes the mean by {stats['C'][1] - stats['B'][1]:.4f}")

fig, axes = plt.subplots(1, 2, figsize=(9, 4.5), sharey=True)
colors = {1: "tab:blue", 3: "tab:orange", 4: "tab:red"}
for ax, (label, ok) in zip(axes, list(rules.items())[:2]):
    for fl in [1, 3, 4]:
        sel = ok & (flag == fl)
        ax.plot(salt[sel], depth[sel], "o", color=colors[fl], label=f"flag {fl}")
    ax.set_title(label)
    ax.set_xlabel("Practical salinity")
axes[0].set_ylabel("Depth (m)")
axes[0].set_ylim(10.5, -0.5)
axes[0].legend()
fig.savefig(OUT / "exercise_4_1_python.png", dpi=120, bbox_inches="tight")
plt.close(fig)

print("Exercise 4.2: a box in the Gulf of Mexico")
ilat = np.flatnonzero((lat >= 24) & (lat <= 28))
ilon = np.flatnonzero((lon >= 265) & (lon <= 275))
sub = nc.variables["sst"][0, 0, ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
print(f"  Python slices: [0, 0, {ilat[0]}:{ilat[-1] + 1}, {ilon[0]}:{ilon[-1] + 1}], shape (lat, lon) {sub.shape}")
print(f"  R: start = c({ilon[0] + 1}, {ilat[0] + 1}, 1, 1), count = c({len(ilon)}, {len(ilat)}, 1, 1)")
print("  missing cells:", int(np.ma.count_masked(sub)))
print(f"  min {sub.min():.2f}, mean {sub.mean():.2f}, max {sub.max():.2f} degrees C")
k = np.ma.filled(sub, -np.inf) == sub.max()
ii, jj = np.nonzero(k)
print("  cells that share the maximum:", len(ii))
for a, b in zip(ii, jj):
    lo = lon[ilon[b]]
    print(f"  warmest cell: {lat[ilat[a]]:.3f} N, {lo:.3f} E, {360 - lo:.3f} W")

# ---------------------------------------------------------------- Part 5
print("Exercise 5.1: how much of the ocean has sea ice?")
sst_all = nc.variables["sst"][0, 0]
ocean = ~np.ma.getmaskarray(sst_all)
ice_raw = raw(ice)[0, 0]
ice_fill = ice._FillValue
icy = ocean & (ice_raw != ice_fill) & (ice_raw >= 15)
w = np.cos(np.deg2rad(lat))[:, None] * np.ones((1, len(lon)))
print(f"  ocean cells {int(ocean.sum())}, icy cells {int(icy.sum())}")
print(f"  share by counting cells: {100 * icy.sum() / ocean.sum():.2f} percent")
print(f"  share by area, weighted by cos(latitude): {100 * w[icy].sum() / w[ocean].sum():.2f} percent")
north = icy & (lat > 0)[:, None]
print(f"  north: {int(north.sum())} icy cells, {100 * north.sum() / icy.sum():.1f} percent of icy cells,"
      f" {100 * w[north].sum() / w[icy].sum():.1f} percent of icy area")
ice.set_auto_maskandscale(True)
dec = ice[0, 0]
decoded = ocean & ~np.ma.getmaskarray(dec) & (np.ma.filled(dec, -1) >= 0.15)
print(f"  cells stored as exactly 15: {int((ocean & (ice_raw == 15)).sum())}")
print(f"  cells with decoded ice >= 0.15: {int(decoded.sum())}")

print("Exercise 5.2: from profiles to a time series")
with netCDF4.Dataset(DATA / "bluehen_deployment_subset.nc") as dep:
    pid = dep.variables["profile_id"][:]
    tsec = dep.variables["time"][:]
    z = dep.variables["depth"][:]
    temp = dep.variables["temperature"][:]
    tflag = dep.variables["temperature_qartod_summary_flag"][:]
    tunits = dep.variables["time"].units
ok = (~np.ma.getmaskarray(temp) & ~np.ma.getmaskarray(z) & (z >= 0) & (z <= 10) & (tflag == 1))
ids = np.unique(pid[ok])
pmean = np.array([float(temp[ok & (pid == q)].mean()) for q in ids])
# The profile time is the midpoint, repeated on every row of the profile.
first = {q: k for k, q in zip(*np.unique(pid, return_index=True)[::-1])}
pday = np.array([f"{netCDF4.num2date(float(tsec[first[q]]), tunits):%Y-%m-%d}" for q in ids])
days = np.unique(pday)
print(f"  readings used: {int(ok.sum())}, profiles with at least one: {len(ids)}")
dmean = []
for dday in days:
    sel = pday == dday
    dmean.append(float(pmean[sel].mean()))
    print(f"  {dday}: {int(sel.sum()):3d} profiles, mean {dmean[-1]:6.2f}")
dmean = np.array(dmean)
k = int(np.argmin(dmean))
print(f"  coldest day: {days[k]}, {dmean[k]:.2f}; last day {days[-1]}, {dmean[-1]:.2f};"
      f" difference {dmean[-1] - dmean[k]:.2f}")
print(f"  mean of all readings: {float(temp[ok].mean()):.3f}")
print(f"  mean of profile means: {pmean.mean():.3f}")
print(f"  mean of daily means: {dmean.mean():.3f}")
with netCDF4.Dataset(DATA / "bluehen_deployment_subset.nc") as dep:
    la = dep.variables["latitude"][:]
    lo = dep.variables["longitude"][:]
print(f"  latitude of the readings used: {float(la[ok].min()):.3f} to {float(la[ok].max()):.3f}")
print(f"  longitude of the readings used: {float(lo[ok].min()):.3f} to {float(lo[ok].max()):.3f}")

fig, ax = plt.subplots()
ax.plot(range(len(days)), dmean, "o-")
ax.plot(k, dmean[k], "o", color="red")
ax.set_xticks(range(len(days)))
ax.set_xticklabels([d[5:] for d in days], rotation=45)
ax.set_xlabel("Profile midpoint date (UTC), month-day")
ax.set_ylabel("Mean temperature, 0 to 10 m (degrees C)")
fig.savefig(OUT / "exercise_5_2_python.png", dpi=120, bbox_inches="tight")
plt.close(fig)
nc.close()

# ---------------------------------------------------------------- Part 6
print("Exercise 6.1: write a file a stranger can use")
with netCDF4.Dataset(DATA / "argo_D1902311_113.nc") as ar:
    pres = ar.variables["PRES_ADJUSTED"][0]
    temp = ar.variables["TEMP_ADJUSTED"][0]
    psal = ar.variables["PSAL_ADJUSTED"][0]
    qc = [np.array([c == b"1" for c in ar.variables[n][0].filled(b" ")])
          for n in ["PRES_ADJUSTED_QC", "TEMP_ADJUSTED_QC", "PSAL_ADJUSTED_QC"]]
    good = (~np.ma.getmaskarray(pres) & ~np.ma.getmaskarray(temp) & ~np.ma.getmaskarray(psal)
            & qc[0] & qc[1] & qc[2])
    P = np.ma.filled(pres, np.nan)[good].astype("f4")
    T = np.ma.filled(temp, np.nan)[good].astype("f4")
    S = np.ma.filled(psal, np.nan)[good].astype("f4")
    juld = float(ar.variables["JULD"][0])
    junits = ar.variables["JULD"].units
    plat, plon = float(ar.variables["LATITUDE"][0]), float(ar.variables["LONGITUDE"][0])
    platform = str(netCDF4.chartostring(ar.variables["PLATFORM_NUMBER"][0])).strip()
    cycle = int(ar.variables["CYCLE_NUMBER"][0])

path61 = OUT / "exercise_6_1_python.nc"
with netCDF4.Dataset(path61, "w", format="NETCDF4") as f:
    f.createDimension("pressure", len(P))
    pv = f.createVariable("pressure", "f4", ("pressure",))
    pv.units = "dbar"
    pv.standard_name = "sea_water_pressure"
    pv.axis = "Z"
    pv.positive = "down"
    tv = f.createVariable("temperature", "f4", ("pressure",))
    tv.units = "degree_Celsius"
    tv.standard_name = "sea_water_temperature"
    sv = f.createVariable("salinity", "f4", ("pressure",))
    sv.units = "1"
    sv.standard_name = "sea_water_practical_salinity"
    tm = f.createVariable("time", "f8")
    tm.units = junits
    tm.standard_name = "time"
    yv = f.createVariable("latitude", "f8")
    yv.units = "degrees_north"
    yv.standard_name = "latitude"
    xv = f.createVariable("longitude", "f8")
    xv.units = "degrees_east"
    xv.standard_name = "longitude"
    pv[:] = P
    tv[:] = T
    sv[:] = S
    tm[...] = juld
    yv[...] = plat
    xv[...] = plon
    f.Conventions = "CF-1.14, ACDD-1.3"
    f.featureType = "profile"
    tv.coordinates = "time latitude longitude"
    sv.coordinates = "time latitude longitude"
    f.title = f"Argo float {platform}, cycle {cycle}, primary profile, adjusted values"
    f.summary = ("Adjusted pressure, temperature, and practical salinity from the first profile "
                 "in the Argo file, keeping levels where all three are present and flagged 1 (good).")
    f.keywords = "Oceans > Ocean Temperature > Water Temperature; Oceans > Salinity/Density > Salinity"
    f.source = f"Argo GDAC, aoml/{platform}/profiles/D{platform}_{cycle}.nc, delayed mode"
    f.platform_number = platform
    f.cycle_number = cycle

with netCDF4.Dataset(path61) as f:
    Pb, Tb, Sb = f.variables["pressure"][:], f.variables["temperature"][:], f.variables["salinity"][:]
    print("  levels:", len(Pb))
    diff = max(float(np.max(np.abs(Pb - P))), float(np.max(np.abs(Tb - T))), float(np.max(np.abs(Sb - S))))
    print("  largest difference after reading back:", diff)
    print("  pressure strictly increasing:", bool(np.all(np.diff(Pb) > 0)))
    k = int(np.argmin(np.abs(Pb - 1000)))
    print(f"  level nearest 1000 dbar: {float(Pb[k]):.2f} dbar, {float(Tb[k]):.3f} degrees C,"
          f" salinity {float(Sb[k]):.3f}")
    print(f"  time {netCDF4.num2date(float(f.variables['time'][...]), junits):%Y-%m-%d %H:%M:%S} UTC,"
          f" position {float(f.variables['latitude'][...]):.3f} N, {float(f.variables['longitude'][...]):.3f} E")
print("  file size in bytes (depends on the library and settings):", path61.stat().st_size)

print("Exercise 6.2: the block average trap")
with netCDF4.Dataset(DATA / "bluehen_deployment_subset.nc") as dep:
    n = len(dep.dimensions["row"])
    sfill = dep.variables["salinity"]._FillValue
    for size in [100000, 250000]:
        total, count, means, nblocks = 0.0, 0, [], 0
        for start in range(0, n, size):
            stop = min(start + size, n)
            salt = raw(dep.variables["salinity"])[start:stop]
            flag = dep.variables["salinity_qartod_summary_flag"][start:stop]
            ok = (salt != sfill) & (flag == 1)
            x = salt[ok].astype("f8")
            total += float(x.sum())
            count += len(x)
            means.append(float(x.mean()))
            nblocks += 1
        print(f"  blocks of {size}: {nblocks} blocks, {count} good values,"
              f" running total mean {total / count:.5f}, mean of block means {np.mean(means):.5f}")
    salt = raw(dep.variables["salinity"])
    flag = dep.variables["salinity_qartod_summary_flag"][:]
    ok = (salt != sfill) & (flag == 1)
    print(f"  read all at once: {float(salt[ok].astype('f8').mean()):.5f}")

# ---------------------------------------------------------------- Part 7
files = sorted(WEEK.glob("oisst-avhrr-v02r01.2026060[1-7].nc"))
print("Exercise 7.1: do the daily files agree?")
print("  files:", len(files))
with netCDF4.Dataset(files[0]) as ref:
    ref_lat, ref_lon = ref.variables["lat"][:], ref.variables["lon"][:]
    ref_vars = {v: (ref.variables[v].dimensions,
                    {a: ref.variables[v].getncattr(a) for a in ref.variables[v].ncattrs()})
                for v in ref.variables}
    ref_dims = {d: len(ref.dimensions[d]) for d in ref.dimensions}
    ref_glob = {a: ref.getncattr(a) for a in ref.ncattrs()}
times, differ_meta, differ_glob = [], 0, set()
for f in files:
    with netCDF4.Dataset(f) as d:
        dims = {k: len(d.dimensions[k]) for k in d.dimensions}
        vars_ = {v: (d.variables[v].dimensions,
                     {a: d.variables[v].getncattr(a) for a in d.variables[v].ncattrs()})
                 for v in d.variables}
        coords_same = (np.array_equal(d.variables["lat"][:], ref_lat)
                       and np.array_equal(d.variables["lon"][:], ref_lon))
        if dims != ref_dims or vars_ != ref_vars or not coords_same:
            differ_meta += 1
        for a in set(ref_glob) | set(d.ncattrs()):
            if a not in ref_glob or a not in d.ncattrs() or ref_glob[a] != d.getncattr(a):
                differ_glob.add(a)
        times.append(float(d.variables["time"][0]))
print("  files whose dimensions, variable attributes, or coordinates differ from the first:", differ_meta)
print("  global attributes that differ between files:", ", ".join(sorted(differ_glob)))
with netCDF4.Dataset(files[0]) as ref:
    tunits = ref.variables["time"].units
print("  time units:", tunits)
print("  time values:", ", ".join(f"{t:.0f}" for t in times))
print("  one day apart and in order:", bool(np.all(np.diff(times) == 1)))

print("Exercise 7.2: a weekly mean map")
cube = np.ma.masked_all((len(files), len(ref_lat), len(ref_lon)))
for k, f in enumerate(files):
    with netCDF4.Dataset(f) as d:
        cube[k] = d.variables["sst"][0, 0]
weekly = cube.mean(axis=0)
vd = cube.count(axis=0)
counts = np.bincount(vd.ravel(), minlength=8)
print("  global cells by number of valid days, 0 to 7:", " ".join(str(c) for c in counts))
w = np.cos(np.deg2rad(ref_lat))[:, None] * np.ones((1, len(ref_lon)))
valid = ~np.ma.getmaskarray(weekly)
print(f"  weekly global mean, unweighted: {float(weekly.mean()):.2f}")
print(f"  weekly global mean, weighted by cos(latitude):"
      f" {float((weekly.filled(0) * w * valid).sum() / (w * valid).sum()):.2f}")
ilat = np.flatnonzero((ref_lat >= 30) & (ref_lat <= 45))
ilon = np.flatnonzero((ref_lon >= 280) & (ref_lon <= 300))
wbox = weekly[ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
print(f"  weekly mean in the box 30 to 45 N, 280 to 300 E: {float(wbox.mean()):.2f}")
change = cube[-1] - cube[0]
cbox = change[ilat[0]:ilat[-1] + 1, ilon[0]:ilon[-1] + 1]
print(f"  change from 1 to 7 June in the box: mean {float(cbox.mean()):+.2f},"
      f" min {float(cbox.min()):+.2f}, max {float(cbox.max()):+.2f}")
print(f"  box cells that warmed: {int((cbox > 0).sum())} of {int(cbox.count())}")

fig, ax = plt.subplots(figsize=(7, 4.5))
pm = ax.pcolormesh(ref_lon[ilon] - 360, ref_lat[ilat], wbox, shading="nearest", cmap="viridis")
fig.colorbar(pm, ax=ax, label="Mean SST, 1 to 7 June 2026 (degrees C)")
ax.set_xlabel("Longitude (degrees east)")
ax.set_ylabel("Latitude (degrees north)")
fig.savefig(OUT / "exercise_7_2_python.png", dpi=120, bbox_inches="tight")
plt.close(fig)
print("plots saved in ../output")
