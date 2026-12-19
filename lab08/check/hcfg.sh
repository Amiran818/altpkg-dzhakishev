#!/bin/sh
# hcfg.sh WORKDIR SRCDIR LABEL [configure args] - конфигурация проекта в окружении hasher
H=$1; SRC=$2; LBL=$3; shift 3
cp "$SRC"/* "$H/chroot/.in/"
hsh-run "$H" -- sh -c 'rm -rf ~/p && mkdir ~/p && cp /.in/* ~/p/ && cd ~/p && ./configure "$@" > cfg.out 2>&1; rc=$?; echo "configure ('"$LBL"'): rc=$rc"; grep -E "^checking for [a-z_]+ in -l|^configure: error" cfg.out; [ $rc -eq 0 ] && make 2>&1 | grep -E "^gcc.* -o " | sed -E "s/ -D([^ \\\\]|\\\\.)*//g"; exit 0' sh "$@" < /dev/null
