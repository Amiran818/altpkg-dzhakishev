#!/bin/sh
# Сравнение результатов rhasher со штатными утилитами: md5sum, sha1sum,
# sha256sum (шестнадцатеричный вид) и base64 (алгоритм с заглавной буквы).
srcdir=${srcdir:-.}
f=$srcdir/tests/sample.txt
s='hello, rhasher'
rc=0
b64() { sed 's/../\\x&/g' | xargs -0 printf '%b' | base64; }
for a in md5 sha1 sha256; do
    A=$(echo $a | sed 's/^./\U&/')
    want_f=$(${a}sum < "$f" | cut -d' ' -f1)
    want_s=$(printf '%s' "$s" | ${a}sum | cut -d' ' -f1)
    got=$(printf '%s %s\n%s "%s\n%s %s\n' "$a" "$f" "$a" "$s" "$A" "$f" | ./rhasher)
    want=$(printf '%s\n%s\n%s\n' "$want_f" "$want_s" "$(printf '%s' "$want_f" | b64)")
    if [ "$got" = "$want" ]; then
        echo "ok $a"
    else
        echo "FAIL $a"; echo "$got"; echo "--- expected"; echo "$want"; rc=1
    fi
done
exit $rc
