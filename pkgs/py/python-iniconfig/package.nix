# the pure-Python wheel PyPI serves: the sdist builds with hatchling, which does not run on a
# Windows build machine yet (as python-filelock)
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-iniconfig";
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "iniconfig";
  source = fetch.file {
    name = "python-iniconfig-${sources.version}-source";
    file = sources.fetch "default";
    as = "iniconfig-${sources.version}-py3-none-any.whl";
  };
}
