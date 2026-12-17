# LibreQuake: free (BSD) Quake 1 game data, in place of id's. `id1/` under share/quake, which is
# what an engine's -basedir names
{ package }:
package {
  name = "librequake";
  install."share/quake/id1" = "id1";
}
