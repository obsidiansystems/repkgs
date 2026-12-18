# the pure-Python wheel PyPI serves: the sdist builds with hatchling, which does not run on a
# Windows build machine yet (its bin/hatchling needs cpython from the gnu set, which has none)
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-filelock";
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "filelock";
  source = fetch.file {
    name = "python-filelock-${sources.version}-source";
    file = sources.fetch "default";
    as = "filelock-${sources.version}-py3-none-any.whl";
  };
}
