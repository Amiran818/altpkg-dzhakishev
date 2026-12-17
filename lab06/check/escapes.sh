#!/bin/bash
# escapes.sh - вывод последовательности обратных косых черт встроенной
# командой echo и внешней /bin/echo в оболочках bash и zsh (ЛР6, задание 3)
printf '%-5s %-10s %-9s %s\n' shell command argument bytes
for sh in bash zsh; do
    for cmd in echo /bin/echo; do
        for arg in "'a\\\\b'" '"a\\b"' 'a\\b'; do
            printf '%-5s %-10s %-9s ' "$sh" "$cmd" "$arg"
            "$sh" -c "$cmd $arg" | od -An -c | tr -s ' ' | sed 's/^ //'
        done
    done
done
