# the pure-Python wheel PyPI serves: the sdist builds with hatchling, which does not run on a
# Windows build machine yet (as python-filelock)
{
  package,
  fetch,
  sources,
}:
package {
  name = "python-colorama";
  uses = [ "python" ];
  python.backend = "wheel";
  python.module = "colorama";
  source = fetch.file {
    name = "python-colorama-${sources.version}-source";
    file = sources.fetch "default";
    as = "colorama-${sources.version}-py2.py3-none-any.whl";
  };
}
