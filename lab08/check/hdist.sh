#!/bin/sh
# hdist.sh WORKDIR TARBALL LABEL [configure args] - сборка дистрибутива
# проекта (make dist) в окружении hasher: configure, make, make check, ldd
H=$1; TB=$2; LBL=$3; shift 3
cp "$TB" "$H/chroot/.in/"
hsh-run "$H" -- sh -c 'rm -rf ~/d && mkdir ~/d && cd ~/d && tar xf /.in/'"$(basename "$TB")"' && cd */ &&
  ./configure "$@" > cfg.out 2>&1; rc=$?; echo "configure ('"$LBL"'): rc=$rc"
  grep -E "rhash|readline|ncurses|^configure: error" cfg.out
  [ $rc -eq 0 ] || exit 0
  make > make.out 2>&1 && grep -E "^gcc.* -o [a-z]+ " make.out
  make check > check.out 2>&1; echo "make check: rc=$?"; grep -E "^# (TOTAL|PASS|FAIL)" check.out | tr "\n" " "; echo
  ldd ./$(sed -n "s/^bin_PROGRAMS = \([a-z]*\).*/\1/p" Makefile) | grep -E "rhash|readline|ncurses"' sh "$@" < /dev/null
