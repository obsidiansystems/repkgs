# NVIDIA's data-center GPU driver for Windows (Tesla/A-series and later, DCH): the driver
# package itself, the .inf files with the .sys, .dll and .cat files they name, out of NVIDIA's
# installer, not the installer. What `pnputil /add-driver <out>\*.inf /subdirs /install` takes;
# nvidia-smi.exe is among them. Unfree, stays out of the public cache.
{
  package,
  fetch,
  sources,
  buildPkgs,
}:
package {
  name = "nvidia-driver";
  platforms.cpu = [ "x86_64" ];
  platforms.os = [ "windows" ];
  # the installer is a 7-Zip self-extracting archive, which bsdtar does not open: fetched as it
  # is and unpacked here
  source = fetch.empty;
  env.installer = sources.fetch "default";
  buildDependencies = [ buildPkgs."7zip" ];
  # NVIDIA's signed files as NVIDIA ships them: the catalog's signature covers them byte for byte
  prebuilt = "ldso";
  phases = [
    {
      name = "unpack";
      run = ''
        x 7zz x $env.installer "-o." Display.Driver
        mkdir $c.out
        mv ...(glob Display.Driver/*) $c.out
      '';
    }
  ];
  exports = false;
}
