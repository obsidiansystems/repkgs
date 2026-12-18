# full-text search engine, a C++ port of Lucene (core and contribs libraries)
{
  package,
  pkgs,
  platform,
}:
package {
  name = "clucene";
  uses = [ "cmake" ];
  patches = [
    ./binary-function.patch
    ./binary-function-more.patch
    ./c++20.patch
    ./libcpp.patch
    ./narrowing.patch
    ./ostream-wchar_t.patch
    ./install-contribs.patch
  ];
  cmake.defs = {
    BUILD_CONTRIBS_LIB = true;
    CMAKE_POLICY_VERSION_MINIMUM = "3.5"; # cmake_minimum_required(VERSION 2.4)
  }
  // (
    if platform.abi == "msvc" then
      {
        # its check links a call to printf, which the UCRT has only inline in stdio.h
        _CL_HAVE_FUNCTION_PRINTF = true;
        # a try_run, which a build for MSVC from the box's windows-gnu does not run: `static const`
        # members with initialisers work
        LUCENE_STATIC_CONSTANT_SYNTAX_EXITCODE = "0";
      }
    else
      { }
  );
  tests.run = false; # its one test, cl_test, is not built by the default target
  dependencies = [
    pkgs.boost
    pkgs.zlib
  ];
}
