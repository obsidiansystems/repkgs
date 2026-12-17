# The AWS Common Runtime's base library. Its cmake modules (AwsCFlags, AwsSharedLibSetup, …) are
# what every other aws-c-* library includes, found through its package config
{ package }:
package {
  name = "aws-c-common";
  uses = [ "cmake" ];
  cmake.defs = {
    BUILD_SHARED_LIBS = true;
    BUILD_TESTING = false;
  };
  tests.run = false;
}
