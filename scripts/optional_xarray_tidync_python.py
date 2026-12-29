# Optional: the same OISST subset with xarray (Python) and tidync (R).
# Python: python optional_xarray_tidync_python.py
from pathlib import Path
import xarray as xr

DATA = Path(__file__).resolve().parent.parent / "data"
ds = xr.open_dataset(DATA / "oisst_20260601.nc")
print(ds.sst)
sub = ds.sst.sel(lat=slice(30, 45), lon=slice(280, 300)).squeeze()
print("subset sizes:", dict(sub.sizes))
print(f"subset mean: {float(sub.mean()):.2f}")
print("time decoded by xarray:", str(ds.time.values[0]))
print("stored type before decoding:", ds.sst.encoding.get("dtype"))
