#!/bin/sh
# Тест: без терминала на стандартном вводе keyscan выдаёт диагностику
# и завершается с ненулевым кодом. Ненулевой код теста - тест не пройден.
expected='standard input is not a terminal'
msg=$(./keyscan < /dev/null 2>&1)
rc=$?
echo "rc=$rc: $msg"
[ "$rc" -ne 0 ] && echo "$msg" | grep -q "$expected"
