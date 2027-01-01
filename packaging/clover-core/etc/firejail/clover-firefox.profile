# Clover GNU/Linux - Firejail profile for Firefox Stable (X11)
include /etc/firejail/default.profile
include /etc/firejail/disable-common.inc
include /etc/firejail/disable-passwdmgr.inc
caps.drop all
netfilter
nodvd
nogroups
noinput
nonewprivs
noroot
notv
protocol unix,inet,inet6
seccomp
shell none
private-tmp
