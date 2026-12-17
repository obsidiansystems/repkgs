# the pure-Python wheel PyPI serves: the sdist builds with hatchling, which does not run on a
# Windows build machine yet (as python-filelock)
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-pygments";
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "pygments";
  source = fetch.file {
    name = "python-pygments-${sources.version}-source";
    file = sources.fetch "default";
    as = "pygments-${sources.version}-py3-none-any.whl";
  };
}
