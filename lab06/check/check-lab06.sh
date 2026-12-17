#!/bin/bash
# Функциональная проверка лабораторной работы 6 (задания 1-7).
# Запуск: bash lab06/check/check-lab06.sh
#
# Задания 1-6 проверяются на эталонном наборе данных из репозитория
# (check/data.txt) и не зависят от состояния стенда; программы
# собираются заново во временном каталоге.
# Группы с пропуском (SKIP) при недоступности ресурса:
#   стенд  - оболочка zsh, локаль ru_RU.UTF-8, /usr/bin/time;
#   hasher - окружение HASHER_DIR (~/hasher-lab06) с собранным пакетом;
#   сеть   - gear-репозиторий GEAR_URL.

# Демонстрационные конструкции (ls | grep, незакавыченные шаблоны) намеренные:
# shellcheck disable=SC1003,SC2010,SC2022,SC2034,SC2035,SC2063,SC2126

set -u

LAB="$(cd "$(dirname "$0")/.." && pwd)"
CHK="$LAB/check"
EXP="$CHK/expected"
LOGS="$LAB/logs"
DATA="$CHK/data.txt"
HASHER_DIR="${HASHER_DIR:-$HOME/hasher-lab06}"
GEAR_URL="${GEAR_URL:-https://github.com/Amiran818/dzhakishev-regex.git}"
PKG=dzhakishev-regex-1.0-alt1
export LC_ALL=C.UTF-8

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/src" "$WORK/glob"
cp "$LAB"/sources/*.c "$LAB"/sources/*.h "$LAB"/sources/Makefile "$WORK/src/"

pass=0
fail=0
skip=0

check() {
    local name="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "PASS  $name"
        pass=$((pass + 1))
    else
        echo "FAIL  $name"
        fail=$((fail + 1))
    fi
}

skip() {
    echo "SKIP  $1 ($2)"
    skip=$((skip + 1))
}

# ---------- задание 1: шаблоны оболочки ----------
cd "$WORK/glob" || exit 1
touch report1.txt report2.txt report10.txt reportA.txt report_b.txt \
      data.csv data1.csv a.c ab.c b.c abc.h notes.md

same_set() { diff <(printf '%s\n' "${@:2}" | sort) "$EXP/glob-$1.txt"; }
t1_suffix() { same_set suffix *.txt; }
t1_one()    { same_set one report?.txt; }
t1_set()    { same_set set report[12].txt; }
t1_range()  { same_set range [a-c]*.[ch]; }
t1_not()    { same_set not report[!0-9].txt; }
t1_case() {
    local f n=0
    for f in *; do
        case $f in report[0-9].txt) n=$((n + 1)) ;; esac
    done
    [ "$n" -eq 2 ]
}
t1_glob_vs_regex() {
    local g r
    g=$(printf '%s\n' a*.c | sort)
    r=$(ls | grep -x 'a*.c')
    [ "$g" = "$(printf 'a.c\nab.c')" ] && [ "$r" = a.c ]
}
t1_quotes() {
    local q u
    q=$(ls | grep 'a*.c' | wc -l)
    # shellcheck disable=SC2062
    u=$(ls | grep a*.c | wc -l)
    [ "$q" -gt 0 ] && [ "$u" -eq 0 ]
}
t1_noglob() {
    local a b
    # shellcheck disable=SC2062
    a=$(ls | grep a*.c | wc -l)
    set -f
    # shellcheck disable=SC2062
    b=$(ls | grep a*.c | wc -l)
    set +f
    [ "$a" -ne "$b" ] && [ "$b" -eq "$(ls | grep 'a*.c' | wc -l)" ]
}
t1_literal() { [ "$(echo *.xyz)" = '*.xyz' ] && [ "$(echo *.h)" = abc.h ]; }

check "1.1 выборка по окончанию имени (*.txt)" t1_suffix
check "1.2 один произвольный символ (report?.txt)" t1_one
check "1.3 набор символов (report[12].txt)" t1_set
check "1.4 диапазон символов ([a-c]*.[ch])" t1_range
check "1.5 исключённый набор (report[!0-9].txt)" t1_not
check "1.6 те же правила в конструкции case" t1_case
check "1.7 a*.c как шаблон и как выражение - разные результаты" t1_glob_vs_regex
check "1.8 незакавыченный аргумент grep раскрывается оболочкой" t1_quotes
check "1.9 set -f меняет поведение той же команды" t1_noglob
check "1.10 шаблон без совпадений передаётся как текст" t1_literal

# ---------- задание 2: виды выражений ----------
cd "$WORK" || exit 1
t2_table() {
    local fl re what n bad=0
    while IFS=$'\t' read -r fl re what n; do
        [ "$(grep "$fl" -c -- "$re" "$DATA")" = "$n" ] || { echo "$re"; bad=1; }
    done < "$CHK/regex-table.txt"
    [ "$bad" -eq 0 ]
}
t2_star() {
    [ "$(grep -c 'x*' "$DATA")" -eq "$(wc -l < "$DATA")" ] &&
    [ "$(grep -cE 'x+' "$DATA")" -lt "$(wc -l < "$DATA")" ]
}
t2_whole() { diff <(grep -xE '[0-9]+' "$DATA") "$EXP/whole-line.txt"; }
t2_leftmost() {
    diff <({ sed -n 2p "$DATA" | grep -ob 'ab*c'; sed -n '2s/ab*c/[&]/p' "$DATA"
             echo xxaxxx | sed 's/x*/[&]/'; echo xxaxxx | grep -ob 'x*'
             echo POSIX:; echo abc | grep -obE 'a|ab'
             echo Perl:; echo abc | grep -obP 'a|ab'; }) "$EXP/leftmost.txt"
}
check "2.1 число совпавших строк по таблице выражений" t2_table
check "2.2 'x*' - все строки, 'x+' - только часть" t2_star
check "2.3 выражение для строки целиком" t2_whole
check "2.4 самое левое, самое длинное совпадение" t2_leftmost

# ---------- задание 3: диалекты, локаль, экранирование ----------
t3_same() {
    diff <(grep 'ab\{2,3\}c' "$DATA") <(grep -E 'ab{2,3}c' "$DATA") &&
    diff <(grep '\(the\|hello\) \1' "$DATA") <(grep -E '(the|hello) \1' "$DATA")
}
t3_dialects() {
    diff <(echo "BRE ab+c: $(grep -c 'ab+c' "$DATA")"
           echo "ERE ab+c: $(grep -cE 'ab+c' "$DATA")"
           echo "BRE b\{2\}: $(grep -c 'b\{2\}' "$DATA")"
           echo "ERE b\{2\}: $(grep -cE 'b\{2\}' "$DATA")") "$EXP/dialects.txt"
}
t3_counts() {
    [ "$(grep -cE 'error|ERROR' "$DATA")" -eq 2 ] &&
    [ "$(grep -cE '[0-9]{4}' "$DATA")" -eq 4 ] &&
    [ "$(grep -cE 'ab{2,3}c' "$DATA")" -eq 1 ]
}
t3_locale() {
    [ "$(LC_ALL=C grep -c '^[[:upper:]]' "$DATA")" -eq 1 ] &&
    [ "$(LC_ALL=ru_RU.UTF-8 grep -c '^[[:upper:]]' "$DATA")" -eq 3 ]
}
t3_escapes() { diff <(bash "$CHK/escapes.sh") "$EXP/escapes.txt"; }

check "3.1 базовая и расширенная записи дают одно множество" t3_same
check "3.2 повторители одного синтаксиса в другом - обычные символы" t3_dialects
check "3.3 альтернатива, точное число и диапазон повторений" t3_counts
if locale -a 2>/dev/null | grep -qix 'ru_RU.utf8'; then
    check "3.4 класс [[:upper:]] зависит от локали (C - 1, ru_RU - 3)" t3_locale
else
    skip "3.4 класс символов и локаль" "нет локали ru_RU.UTF-8"
fi
if command -v zsh >/dev/null; then
    check "3.5 обратные косые черты в bash и zsh (echo, /bin/echo)" t3_escapes
else
    skip "3.5 обратные косые черты в bash и zsh" "нет zsh"
fi

# ---------- задание 4: карманы и замена ----------
t4_repeat() {
    diff <(grep -E '\<([[:alpha:]]+) \1\>|(..)\2' "$DATA") "$EXP/repeat.txt" &&
    ! grep -E '\<([[:alpha:]]+) \1\>|(..)\2' "$DATA" | grep -qx 'alpha beta gamma'
}
t4_ref10() {
    diff <(echo "x0 xx0 xxx0" | grep -oE '(x)\10'
           echo abcdefghij | sed -E 's/(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)/\10|\9/') "$EXP/ref10.txt" &&
    [ "$(echo "x0 xx0 xxx0" | grep -oE '(x)\10')" = "$(echo "x0 xx0 xxx0" | grep -oE '(x)\1(0)')" ]
}
t4_once_global() {
    local a b
    a=$(sed -n 7p "$DATA" | sed 's/an/AN/')
    b=$(sed -n 7p "$DATA" | sed 's/an/AN/g')
    [ "$a" != "$b" ] && [ "$a" = "$(cat "$EXP/once.txt")" ] && [ "$b" = "$(cat "$EXP/global.txt")" ]
}
t4_nested() {
    diff <(sed -n 17p "$DATA" |
           sed -E 's/((([0-9]{4})-([0-9]{2}))-([0-9]{2}))/1=\1 2=\2 3=\3 4=\4 5=\5/') "$EXP/nested.txt"
}
t4_y_vs_s() {
    diff <(sed -n 2p "$DATA" | sed 'y/abc/xyz/') "$EXP/y.txt" &&
    diff <(sed -n 2p "$DATA" | sed 's/abc/xyz/g') "$EXP/s.txt" &&
    ! diff -q "$EXP/y.txt" "$EXP/s.txt"
}
check "4.1 обратная ссылка находит повторяющиеся фрагменты" t4_repeat
check "4.2 \\10 - ссылка на карман 1 и цифра 0" t4_ref10
check "4.3 однократная и глобальная замена различаются" t4_once_global
check "4.4 нумерация вложенных карманов по открывающей скобке" t4_nested
check "4.5 посимвольная замена y и замена s различаются" t4_y_vs_s

# ---------- задание 5: dzgrep ----------
cd "$WORK/src" || exit 1
t5_build() { make -s TESTDIR="$CHK" dzgrep dzsubst dzgrep-leak && [ -x dzgrep ] && [ -x dzgrep-leak ]; }
t5_vs_grep() {
    local re n=0
    while IFS= read -r re; do
        diff <(grep -E -- "$re" "$DATA") <(./dzgrep -- "$re" < "$DATA") || return 1
        n=$((n + 1))
    done < "$CHK/grep-cases.txt"
    [ "$n" -ge 5 ]
}
t5_groups() { diff <(./dzgrep -g '([a-z_]+[0-9]*) = ([0-9]+)' < "$DATA") "$EXP/groups.txt"; }
t5_positions() {
    # каждая запись кармана: подстрока по позициям равна выведенному тексту
    local line no rest k so eo txt bad=0
    while IFS= read -r rest; do
        case $rest in
            [0-9]*:\ *) no=${rest%%:*}; line=$(sed -n "${no}p" "$DATA") ;;
            *) read -r k so txt <<< "$rest"
               eo=${so#*-}; so=${so%-*}; txt=${txt#\'}; txt=${txt%\'}
               [ "${line:$so:$((eo - so))}" = "$txt" ] || bad=1 ;;
        esac
    done < <(./dzgrep -g '([a-z_]+[0-9]*) = ([0-9]+)' < "$DATA")
    [ "$bad" -eq 0 ]
}
t5_errors() {
    local rc1 rc2 e1 e2
    ./dzgrep < "$DATA" > /dev/null 2> e1.txt; rc1=$?
    ./dzgrep '(ab' < "$DATA" > /dev/null 2> e2.txt; rc2=$?
    e1=$(cat e1.txt); e2=$(cat e2.txt)
    [ "$rc1" -eq 2 ] && [ "$rc2" -eq 2 ] && [ -n "$e1" ] &&
    [ "$e2" = "dzgrep: '(ab': Unmatched ( or \\(" ]
}
t5_memory() {
    local a b
    seq 1 300000 | sed 's/$/ line of the big input file/' > big.txt
    a=$(/usr/bin/time -f %M ./dzgrep '^300000 ' < big.txt 2>&1 >/dev/null | tail -1)
    b=$(/usr/bin/time -f %M ./dzgrep-leak '^300000 ' < big.txt 2>&1 >/dev/null | tail -1)
    [ "$b" -gt $((a * 4)) ]
}
check "5.1 сборка dzgrep, dzsubst и варианта с утечкой" t5_build
check "5.2 вывод dzgrep совпадает с grep -E (не менее 5 выражений)" t5_vs_grep
check "5.3 вывод карманов совпадает с эталоном" t5_groups
check "5.4 позиции карманов соответствуют подстрокам" t5_positions
check "5.5 без параметра и с неверным выражением - код 2, текст regerror" t5_errors
if [ -x /usr/bin/time ]; then
    check "5.6 без освобождения памяти расход заметно выше" t5_memory
else
    skip "5.6 расход памяти" "нет /usr/bin/time"
fi

# ---------- задание 6: dzsubst ----------
t6_vs_sed() { make -s TESTDIR="$CHK" check; }
t6_cases() { [ "$(grep -c '^ok' "$CHK/subst-cases.txt")" -ge 10 ] && grep -q '^err' "$CHK/subst-cases.txt"; }
t6_badref() {
    local out rc
    out=$(./dzsubst '(a)' '\2' abc 2>&1 >/dev/null); rc=$?
    [ "$rc" -ne 0 ] && [[ $out == *"invalid reference \\2"* ]]
}
t6_badre() {
    local out rc
    out=$(./dzsubst '(a' x abc 2>&1 >/dev/null); rc=$?
    [ "$rc" -eq 2 ] && [ "$out" = "dzsubst: '(a': Unmatched ( or \\(" ]
}
bs() { ./dzsubst -x "$1" | od -An -c | grep -o '\\' | wc -l; }
t6_backslash() {
    [ "$(bs 'a\\b')" -eq 2 ] && [ "$(bs "a\\b")" -eq 1 ] && [ "$(bs a\\b)" -eq 1 ] &&
    diff <(./dzsubst -x 'a\\b' | hexdump -C; ./dzsubst -x "a\\b" | hexdump -C
           ./dzsubst -x a\\b | hexdump -C; ./dzsubst -x $'a\\\\b' | hexdump -C) \
         <(grep '^0' "$EXP/backslash.txt")
}
t6_color() { ./dzsubst -c '(a)(b)' '\2\1' xab | grep -q $'\033\\[1;3[0-9]m'; }
check "6.1 вывод dzsubst совпадает с sed -E (make check)" t6_vs_sed
check "6.2 набор: не менее 10 корректных случаев и ошибочные" t6_cases
check "6.3 ссылка на несуществующий карман - диагностика и код" t6_badref
check "6.4 неверное выражение - сообщение regerror, код 2" t6_badre
check "6.5 число обратных косых черт для трёх способов записи" t6_backslash
check "6.6 режим выделения карманов цветом" t6_color

# ---------- задание 7: GEAR и hasher ----------
t7_log() {
    grep -q "Wrote: .*/RPMS/x86_64/$PKG.x86_64.rpm" "$LOGS/07-gear-hsh.log" &&
    grep -q 'dzsubst: 16' "$LOGS/07-gear-hsh.log"
}
t7_gear() {
    git clone -q "$GEAR_URL" "$WORK/gear" &&
    [ "$(cat "$WORK/gear/.gear/rules")" = 'tar: . name=@name@-@version@' ] &&
    [ -f "$WORK/gear/dzhakishev-regex.spec" ] && [ -f "$WORK/gear/dzsubst.c" ] &&
    git -C "$WORK/gear" rev-parse -q --verify refs/tags/1.0-alt1 &&
    ! git -C "$WORK/gear" ls-files | grep -qE '\.(tar|gz|bz2|xz)$'
}
R="$HASHER_DIR/repo/x86_64/RPMS.hasher"
t7_repo() {
    [ "$(rpm -qp --qf '%{VERSION}-%{RELEASE}' "$R/$PKG.x86_64.rpm")" = 1.0-alt1 ] &&
    [ "$(rpm -qp --qf '%{VERSION}-%{RELEASE}' "$R/dzhakishev-regex-debuginfo-1.0-alt1.x86_64.rpm")" = 1.0-alt1 ]
}
t7_files() { [ "$(rpm -qpl "$R/$PKG.x86_64.rpm")" = "$(printf '/usr/bin/dzgrep\n/usr/bin/dzsubst')" ]; }
t7_installed() {
    local out
    out=$(hsh-run "$HASHER_DIR" -- sh -c 'cd /.in && which dzgrep dzsubst &&
          dzgrep -g "([a-z_]+[0-9]*) = ([0-9]+)" < data.txt' < /dev/null 2>/dev/null) &&
    diff <(echo "$out" | tail -n +3) "$EXP/groups.txt" &&
    [ "$(hsh-run "$HASHER_DIR" -- dzsubst '([0-9]{4})-([0-9]{2})-([0-9]{2})' '\3.\2.\1' 'date 2026-11-25' < /dev/null)" = 'date 25.11.2026' ]
}
check "7.1 сборка из gear-репозитория завершилась (журнал, %check)" t7_log
if timeout 30 git ls-remote "$GEAR_URL" >/dev/null 2>&1; then
    check "7.2 gear-репозиторий: .gear/rules, spec, тег, без архивов" t7_gear
else
    skip "7.2 gear-репозиторий" "нет доступа к $GEAR_URL"
fi
if [ -f "$R/$PKG.x86_64.rpm" ]; then
    check "7.3 основной и debuginfo-пакет с одинаковыми версией и релизом" t7_repo
    check "7.4 в пакете ровно два файла в /usr/bin" t7_files
    if [ -f "$HASHER_DIR/chroot/.in/data.txt" ] && command -v hsh-run >/dev/null; then
        check "7.5 в чистом окружении программы работают по эталону" t7_installed
    else
        skip "7.5 запуск в окружении" "нет установленного пакета в $HASHER_DIR"
    fi
else
    skip "7.3-7.5 пакет в окружении hasher" "нет $R/$PKG.x86_64.rpm"
fi

echo
echo "Итого: PASS=$pass FAIL=$fail SKIP=$skip"
[ "$fail" -eq 0 ]
