# the pure-Python wheel PyPI serves: the sdist builds with hatchling, which does not run on a
# Windows build machine yet (its bin/hatchling needs cpython from the gnu set, which has none)
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-fsspec";
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "fsspec";
  source = fetch.file {
    name = "python-fsspec-${sources.version}-source";
    file = sources.fetch "default";
    as = "fsspec-${sources.version}-py3-none-any.whl";
  };
}
