#!/bin/sh
# Подача команд не с терминала: весь поток обрабатывается до конца ввода,
# ошибки идут в stderr и не прерывают работу; вывод сверяется с эталоном.
srcdir=${srcdir:-.}
cd "$srcdir/tests" 2>/dev/null || exit 1
"$OLDPWD/rhasher" < commands.txt > "$OLDPWD/pipe.out" 2> "$OLDPWD/pipe.err"
rc=$?
cd "$OLDPWD" || exit 1
[ $rc -eq 0 ] && diff -u "$srcdir/tests/expected.txt" pipe.out &&
    [ "$(wc -l < pipe.err)" -eq 3 ]
