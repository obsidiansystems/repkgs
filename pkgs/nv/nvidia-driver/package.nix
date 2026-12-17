# NVIDIA's data-center GPU driver for Windows (Tesla/A-series and later, DCH): the driver
# package itself, the .inf files with the .sys, .dll and .cat files they name, out of NVIDIA's
# installer, not the installer. What `pnputil /add-driver <out>\*.inf /subdirs /install` takes;
# nvidia-smi.exe is among them. Unfree, stays out of the public cache.
#
# Not a `package`: its DLLs and programs are installed by the .inf into the driver store and
# System32 and run from there, against each other (nvcuda.dll, nvml.dll), so finish's checks of
# what a PE imports do not apply, and the files must stay byte for byte as the catalog's
# signature covers them. The installer is a 7-Zip self-extracting archive, which bsdtar does not
# open: fetched as it is and its Display.Driver directory taken out with 7zz
{
  fetch,
  sources,
  platform,
}:
fetch.sevenZip {
  name = "nvidia-driver-${sources.version}";
  archive = sources.fetch "default";
  member = "Display.Driver";
}
// {
  pname = "nvidia-driver";
  platform = platform.name;
  # what `package` would say for `platforms.os = [ "windows" ]; platforms.cpu = [ "x86_64" ]`
  supported = platform.os == "windows" && platform.cpu == "x86_64";
}
