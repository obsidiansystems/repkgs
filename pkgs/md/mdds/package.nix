# multi-dimensional data structures, header-only. Its autotools build only installs the headers
# and mdds-<api>.pc, which a copy does on every platform (configure knows no MSVC)
{ package }:
package {
  name = "mdds";
  phases = [
    {
      name = "install";
      run = ''
        let ac = (open configure.ac)
        let major = ($ac | parse -r 'mdds_api_version_major\], \[([0-9]+)' | get 0.capture0)
        let minor = ($ac | parse -r 'mdds_api_version_minor\], \[([0-9]+)' | get 0.capture0)
        let api = $"($major).($minor)"
        mkdir $"($c.out)/include/mdds-($api)" $"($c.out)/share/pkgconfig"
        cp -r include/mdds $"($c.out)/include/mdds-($api)/"
        rm ...(glob $"($c.out)/include/**/{Makefile.*,*.in}")
        open --raw misc/mdds.pc.in
        | str replace "@prefix@" "''${pcfiledir}/../.." | str replace "@includedir@" "''${prefix}/include"
        | str replace -a "@MDDS_API_VERSION@" $api | str replace "@VERSION@" $c.spec.version
        | save $"($c.out)/share/pkgconfig/mdds-($api).pc"
      '';
    }
  ];
}
