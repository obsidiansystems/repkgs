{ package }:
package {
  name = "python-typing-extensions";
  uses = [ "python" ];
  python.backend = "flit_core";
  python.module = "typing_extensions";
}
