# Part 3: metadata conventions in practice (Python)
# Time encoding, packed data, fill values, and quality flags.
# Run from the scripts folder: python part3_conventions_python.py
from pathlib import Path
import numpy as np
import netCDF4

DATA = Path(__file__).resolve().parent.parent / "data"

# --- Time encoding: OISST stores time as "days since 1978-01-01 12:00:00".
nc = netCDF4.Dataset(DATA / "oisst_20260601.nc")
t = nc.variables["time"]
print("OISST time")
print("  units:", t.units)
print("  stored value:", t[0])
print("  decoded:", netCDF4.num2date(t[0], t.units, calendar=getattr(t, "calendar", "standard")))

# --- Packed data: sst is stored as 16-bit integers.
sst = nc.variables["sst"]
lat = nc.variables["lat"][:]
lon = nc.variables["lon"][:]
i = int(np.argmin(np.abs(lat - 35.125)))
j = int(np.argmin(np.abs(lon - 285.125)))
sst.set_auto_maskandscale(False)
raw = int(sst[0, 0, i, j])
scale = float(sst.scale_factor)
offset = float(sst.add_offset)
print("OISST sst at", float(lat[i]), "N,", float(lon[j]), "E")
print("  raw stored value:", raw)
print(f"  unpacked = raw * {scale:.2f} + {offset:.2f} = {raw * scale + offset:.2f}")
sst.set_auto_maskandscale(True)
print(f"  value returned with automatic unpacking: {float(sst[0, 0, i, j]):.2f}")

# Fill values are compared with the stored (packed) values before unpacking.
raw_all = sst[0, 0, :, :]
sst.set_auto_maskandscale(False)
stored = sst[0, 0, :, :]
print("  cells equal to the fill value -999:", int((stored == -999).sum()), "of", stored.size)
print("  masked cells after automatic decoding:", int(np.ma.count_masked(raw_all)))
nc.close()

# --- Fill values and flags in the Blue Hen profile.
bh = netCDF4.Dataset(DATA / "bluehen_profile.nc")
sal = bh.variables["salinity"]
print("Blue Hen salinity")
print("  _FillValue:", float(sal._FillValue))
print("  valid_min:", float(sal.valid_min), " valid_max:", float(sal.valid_max))
print("  rows masked with library defaults:", int(np.ma.count_masked(sal[:])), "of", sal.size)
sal.set_auto_maskandscale(False)
stored = sal[:]
fill = stored == sal._FillValue  # compare with the fill value stored in the file
print("  rows equal to the fill value:", int(fill.sum()))
print("  range of the other rows:", f"{stored[~fill].min():.2f}", "to", f"{stored[~fill].max():.2f}")
flag = bh.variables["salinity_qartod_summary_flag"]
values = flag.flag_values
meanings = flag.flag_meanings.split()
print("  salinity summary flags:")
for v, m in zip(values, meanings):
    print(f"    {int(v)} {m}: {int((flag[:] == v).sum())}")
bh.close()

# --- Argo uses a different time origin and character flags.
ar = netCDF4.Dataset(DATA / "argo_D1902311_113.nc")
juld = ar.variables["JULD"]
print("Argo JULD")
print("  units:", juld.units)
print("  stored value:", repr(float(juld[0])))
print("  decoded:", netCDF4.num2date(juld[0], juld.units).strftime("%Y-%m-%d %H:%M:%S"))
qc = netCDF4.chartostring(ar.variables["PSAL_ADJUSTED_QC"][1])
chars, counts = np.unique(list(str(qc)), return_counts=True)
print("  PSAL_ADJUSTED_QC characters in profile 2:",
      ", ".join(f"'{'blank' if c == ' ' else c}'={n}" for c, n in zip(chars, counts)))
ar.close()
