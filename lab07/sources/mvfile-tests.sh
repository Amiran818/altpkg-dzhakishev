#!/bin/sh
# mvfile-tests.sh - тесты mvfile по таблице «ситуация - код возврата -
# состояние файлов» (ЛР7, задания 5-6).
#
#   sh mvfile-tests.sh ./mvfile ./nodelete.so
#
# Для каждой ситуации создаётся отдельный каталог; печатается строка
#   NN ситуация: rc=КОД src=yes|no dst=yes|no[ data=same|diff] | диагностика
# Ошибки, которые нельзя получить обычными средствами, внедряются strace.
# Номера вызовов: до main загрузчик выполняет один read и два close.

MV=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
PRELOAD=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
STRACE=${STRACE:-strace}
LC_ALL=C
export LC_ALL
TOP=$(mktemp -d)
trap 'chmod -R u+rwx "$TOP"; rm -rf "$TOP"' EXIT
n=0

state() {
    s=no; d=no
    [ -e src.txt ] && s=yes
    [ -e out/dst.txt ] && d=yes
    printf 'src=%s dst=%s' "$s" "$d"
    if [ "$d" = yes ] && [ -n "${1:-}" ]; then
        cmp -s "$1" out/dst.txt && printf ' data=same' || printf ' data=diff'
    fi
}

# run ОПИСАНИЕ ЭТАЛОН_ДАННЫХ КОМАНДА... - запуск в подготовленном каталоге
run() {
    what=$1 ref=$2
    shift 2
    "$@" > /dev/null 2> err.txt
    rc=$?
    printf '%02d %s: rc=%d %s | %s\n' "$n" "$what" "$rc" "$(state "$ref")" "$(head -1 err.txt)"
}

# новый каталог: src.txt (18 338 байт - больше буфера 4096), каталог out/
case_dir() {
    n=$((n + 1))
    d="$TOP/$n"
    mkdir -p "$d/out"
    cd "$d" || exit 1
    seq 1 3889 | head -c 20000 > src.txt
    cp src.txt orig.txt
}

case_dir; run "нет параметров" "" "$MV"
case_dir; rm src.txt; run "нет исходного файла" "" "$MV" src.txt out/dst.txt
case_dir; chmod 000 src.txt; run "нет прав на чтение" "" "$MV" src.txt out/dst.txt; chmod 644 src.txt
case_dir; chmod 555 out; run "нет прав на запись в каталог" "" "$MV" src.txt out/dst.txt; chmod 755 out
case_dir; run "успешный перенос" orig.txt "$MV" src.txt out/dst.txt
case_dir; echo old > out/dst.txt; run "целевой файл существует" orig.txt "$MV" src.txt out/dst.txt
case_dir; run "ошибка read (EIO)" "" \
    $STRACE -qq -o /dev/null -e trace=read -e inject=read:error=EIO:when=2 "$MV" src.txt out/dst.txt
case_dir; run "ошибка write (ENOSPC)" "" \
    $STRACE -qq -o /dev/null -e trace=write -e inject=write:error=ENOSPC:when=1 "$MV" src.txt out/dst.txt
case_dir; run "ошибка close (EIO)" "" \
    $STRACE -qq -o /dev/null -e trace=close -e inject=close:error=EIO:when=4 "$MV" src.txt out/dst.txt
case_dir; run "неполное чтение (read=0)" "" \
    $STRACE -qq -o /dev/null -e trace=read -e inject=read:retval=0:when=3 "$MV" src.txt out/dst.txt
case_dir; run "ошибка unlink (EACCES)" orig.txt \
    $STRACE -qq -o /dev/null -e trace=unlink -e inject=unlink:error=EACCES:when=1 "$MV" src.txt out/dst.txt
case_dir; NODELETE=src LD_PRELOAD=$PRELOAD run "unlink запрещён nodelete.so" orig.txt "$MV" src.txt out/dst.txt
