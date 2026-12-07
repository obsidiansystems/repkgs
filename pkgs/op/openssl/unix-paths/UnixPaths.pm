# Native Windows perl dressed as MSYS's for OpenSSL's mingw build, whose Makefile is for a POSIX
# shell: File::Spec's Unix flavour, the working directory with forward slashes, and C:/ absolute
package UnixPaths;
use Cwd (); # loaded first: it picks its implementation by $^O
BEGIN { $^O = 'msys' }
no strict 'refs';
no warnings 'redefine';
for my $name (qw(getcwd cwd fastcwd fastgetcwd abs_path realpath fast_abs_path)) {
  my $orig = \&{"Cwd::$name"};
  *{"Cwd::$name"} = sub { my $dir = $orig->(@_); $dir =~ tr{\\}{/} if defined $dir; $dir };
}
require File::Spec::Unix;
*File::Spec::Unix::file_name_is_absolute = sub { $_[1] =~ m{^(?:[A-Za-z]:)?/} };
1;
