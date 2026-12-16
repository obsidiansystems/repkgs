# Microsoft's port of OpenSSH to Windows (Win32-OpenSSH), the sshd and ssh that ship with
# Windows. Built from its Visual Studio projects in contrib/win32/openssh, against LibreSSL as
# upstream has it (from vcpkg)
{
  package,
  pkgs,
}:
package {
  name = "win32-openssh";
  platforms.libc = [ "msvc" ];
  uses = [ "vcxproj" ];
  patches = [
    ./clang.patch
    # opt-in UAC filtering of administrators' session tokens (`FilterAdministratorToken`)
    ./filter-admin-token.patch
  ];
  # the server with its helpers (sftp-server, ssh-shellhost for pty sessions), the client tools
  # and the agent, with the static libraries they link by name
  # (posix_compat, libssh, openbsd_compat). None of them names the others in a ProjectReference
  vcxproj.projects = map (p: "contrib/win32/openssh/${p}.vcxproj") [
    "win32iocompat"
    "openbsd_compat"
    "libssh"
    "sshd"
    "sshd-session"
    "sshd-auth"
    "keygen"
    "sftp-server"
    "ssh-shellhost"
    "ssh"
    "scp"
    "sftp"
    "ssh-agent"
    "ssh-add"
  ];
  # what config.vcxproj's pre-build step (config.ps1) writes, and the properties the projects
  # take from Visual Studio's solution
  phases.before."vcxproj.configure" = [
    "win32ssh.properties"
    "win32ssh.config"
  ];
  # the static libraries first: the programs link them through -L$(OutDir), no edge in build.ninja
  phases.before."vcxproj.build" = [ "win32ssh.libs" ];
  # sshd runs sshd-session and sshd-auth from its own directory
  phases.after."vcxproj.install" = [ "win32ssh.layout" ];
  dependencies = [
    pkgs.libressl
    pkgs.zlib
  ];
  tests.run = false;
}
