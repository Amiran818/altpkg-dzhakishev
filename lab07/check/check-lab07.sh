#!/bin/bash
# Функциональная проверка лабораторной работы 7 (задания 1-7).
# Запуск: bash lab07/check/check-lab07.sh
#
# Программы собираются заново во временном каталоге из lab07/sources;
# эталонные выводы тестов лежат в lab07/check/expected.
# Группы с пропуском (SKIP) при недоступности ресурса:
#   стенд  - ltrace, gdb, strace с поддержкой -k, tracefs (права root);
#   hasher - окружение HASHER_DIR (~/hasher-lab07) с собранным пакетом;
#   сеть   - gear-репозиторий GEAR_URL.

set -u

LAB="$(cd "$(dirname "$0")/.." && pwd)"
EXP="$LAB/check/expected"
LOGS="$LAB/logs"
HASHER_DIR="${HASHER_DIR:-$HOME/hasher-lab07}"
GEAR_URL="${GEAR_URL:-https://github.com/Amiran818/dzhakishev-mvfile.git}"
PKG=dzhakishev-mvfile-1.0-alt1
export LC_ALL=C

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/src" "$WORK/t"
cp "$LAB"/sources/*.c "$LAB"/sources/Makefile "$LAB"/sources/mvfile-tests.sh "$WORK/src/"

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

if ! command -v strace >/dev/null || ! make -s -C "$WORK/src" all demo >/dev/null 2>&1; then
    echo "FAIL  сборка программ или нет strace"
    exit 1
fi
cd "$WORK/src" || exit 1
cp rnd rnd-nodebug && strip rnd-nodebug

# ---------- задание 1: трассировка системных вызовов и фильтры ----------
CMD='ls /usr'
lines() { strace "$@" $CMD 2>&1 >/dev/null | wc -l; }
t1_stderr() {
    strace /usr/bin/true > "$WORK/t/out" 2> "$WORK/t/err" &&
    [ ! -s "$WORK/t/out" ] && [ -s "$WORK/t/err" ]
}
t1_summary() {
    strace -c -S calls $CMD 2>&1 >/dev/null | tail -1 | grep -q 'total'
}
t1_filters() {
    local all file open nz path
    all=$(lines)
    file=$(lines -e trace=%file)
    open=$(lines -e trace=openat)
    nz=$(lines -z -e trace=openat)
    path=$(lines -z -P /etc/ld.so.cache)
    [ "$all" -gt "$file" ] && [ "$file" -gt "$open" ] && [ "$open" -ge "$nz" ] && [ "$nz" -gt "$path" ]
}
t1_z() {
    [ "$(strace -e trace=openat cat /etc/hostname /nonexistent 2>&1 >/dev/null | grep -c ENOENT)" -ge 1 ] &&
    ! strace -z -e trace=openat cat /etc/hostname /nonexistent 2>&1 >/dev/null | grep -q ENOENT
}
t1_y() {
    strace -y -e trace=read ./rnd y 2>&1 >/dev/null | grep -q 'read(3</usr/lib64/libc.so.6>'
}
check "1.1 протокол трассировки выводится в стандартный поток ошибок" t1_stderr
check "1.2 сводка -c завершается строкой total" t1_summary
check "1.3 фильтры сокращают протокол: все > %file > openat > -z > -P" t1_filters
check "1.4 -z убирает из протокола неуспешные вызовы" t1_z
check "1.5 ключ -y показывает путь файла у дескриптора" t1_y

# ---------- задание 2: дочерние процессы ----------
SH='ls /usr | wc -l; date +%Y > /dev/null; uname -s'
t2_follow() {
    local a b
    a=$(strace -e trace=execve sh -c "$SH" 2>&1 >/dev/null | grep -c '^execve')
    b=$(strace -f -e trace=execve sh -c "$SH" 2>&1 >/dev/null | grep -c 'execve(')
    [ "$a" -lt "$b" ]
}
t2_programs() {
    [ "$(strace -f -qq -e trace=execve -o "$WORK/t/ex" sh -c "$SH" >/dev/null &&
         grep -o 'execve("[^"]*' "$WORK/t/ex" | sed 's/.*\///' | sort -u | tr '\n' ' ')" = \
      'date ls sh uname wc ' ]
}
t2_pid() {
    strace -f -o "$WORK/t/f" sh -c "$SH" >/dev/null &&
    ! grep -qvE '^[0-9]+ ' "$WORK/t/f"
}
t2_compact() {
    strace -fqo "$WORK/t/c1" -e trace=execve,exit_group sh -c "$SH" >/dev/null &&
    strace -f -q -o "$WORK/t/c2" -e trace=execve,exit_group sh -c "$SH" >/dev/null &&
    diff <(grep -o 'execve("[^"]*' "$WORK/t/c1" | sort) <(grep -o 'execve("[^"]*' "$WORK/t/c2" | sort)
}
check "2.1 с -f в протоколе больше execve, чем без него" t2_follow
check "2.2 запущенные программы: sh, ls, wc, date, uname" t2_programs
check "2.3 при -f каждая строка протокола начинается с PID" t2_pid
check "2.4 объединённые ключи -fqo равнозначны раздельным" t2_compact
if strace -k -e trace=getpid ./rnd k 2>&1 >/dev/null | grep -q '^ >'; then
    t2_stack() {
        strace -k -e trace=getpid ./rnd k 2>&1 >/dev/null | grep -q 'rnd(main+' &&
        ! strace -k -e trace=getpid ./rnd-nodebug k 2>&1 >/dev/null | grep -q '(main+'
    }
    check "2.5 -k: имя main видно только у файла с таблицей символов" t2_stack
else
    skip "2.5 стек вызовов -k" "strace собран без поддержки -k"
fi

# ---------- задание 3: уровни трассировки ----------
if command -v ltrace >/dev/null; then
    t3_levels() {
        ltrace ./rnd l 2>&1 >/dev/null | grep -q '^rand()' &&
        ! strace ./rnd l 2>&1 >/dev/null | grep -q '^rand'
    }
    t3_user() {
        [ "$(ltrace ./rnd l 2>&1 >/dev/null | grep -c '^rand()')" -eq 5 ] &&
        strace -e trace=getpid ./rnd l 2>&1 >/dev/null | grep -q '^getpid()'
    }
    t3_static() {
        ltrace ./rnd-static s 2>&1 | grep -q "Couldn't find .dynsym" &&
        ! ltrace ./rnd-static s 2>&1 | grep -q 'rand('
    }
    check "3.1 ltrace видит rand(), strace - нет" t3_levels
    check "3.2 rand x5 без системных вызовов, getpid - системный вызов" t3_user
    check "3.3 статический файл: ltrace не находит .dynsym" t3_static
else
    skip "3.1-3.3 трассировка библиотечных вызовов" "нет ltrace"
fi
TRACERS=""
for d in /sys/kernel/tracing /sys/kernel/debug/tracing; do
    [ -r "$d/available_tracers" ] && TRACERS=$(cat "$d/available_tracers" 2>/dev/null) && break
done
if [ -n "$TRACERS" ]; then
    check "3.4 перечень трассировщиков ядра содержит function и nop" \
        bash -c "echo '$TRACERS' | grep -qw function && echo '$TRACERS' | grep -qw nop"
else
    check "3.4 перечень трассировщиков ядра сохранён в журнале" \
        grep -qw function "$LOGS/03-tracers.txt"
fi
if [ "$(cat /proc/sys/kernel/yama/ptrace_scope 2>/dev/null)" = 1 ] && [ "$(id -u)" != 0 ]; then
    t3_ptrace() {
        local p r=0
        sleep 30 & p=$!
        sleep 0.2
        strace -p "$p" 2>&1 | grep -q 'ptrace(PTRACE_SEIZE' || r=1
        if command -v gdb >/dev/null; then
            gdb -q -batch -p "$p" 2>&1 | grep -qiE 'ptrace|not permitted' || r=1
        fi
        kill "$p"
        return $r
    }
    check "3.5 ptrace_scope=1: strace и gdb не подключаются к чужому процессу" t3_ptrace
else
    skip "3.5 ограничение ptrace" "ptrace_scope не 1 или запуск от root"
fi

# ---------- задание 4: LD_PRELOAD ----------
t4_symbols() {
    nm -D rnd | grep -qE '^ +U rand(@|$)' && nm -D fakerand.so | grep -qE ' T rand$'
}
t4_preload() {
    { LD_PRELOAD=./fakerand.so ./rnd fake; LD_PRELOAD=./fakerand.so ./rnd fake
      LD_PRELOAD=./fakerand.so ./rnd fake; } > "$WORK/t/pre" &&
    diff "$WORK/t/pre" "$EXP/rnd-preload.txt"
}
t4_plain() {
    { ./rnd plain; ./rnd plain; ./rnd plain; } > "$WORK/t/plain" &&
    [ "$(sort -u "$WORK/t/plain" | wc -l)" -gt 1 ] &&
    ! diff -q "$WORK/t/plain" "$EXP/rnd-preload.txt" &&
    diff <(sed 's/[0-9]\+/N/g' "$WORK/t/plain") <(sed 's/[0-9]\+/N/g' "$EXP/rnd-plain.txt")
}
t4_order() {
    local l
    l=$(LD_PRELOAD=./fakerand.so ldd ./rnd | grep -nE 'fakerand|libc\.so' | cut -d: -f1 | tr '\n' ' ')
    set -- $l
    [ $# -eq 2 ] && [ "$1" -lt "$2" ] && ! ldd ./rnd | grep -q fakerand
}
t4_static() { LD_PRELOAD=./fakerand.so ./rnd-static s | grep -vq '42 42 42 42 42'; }
check "4.1 rand не определён в rnd (U) и определён в fakerand.so (T)" t4_symbols
check "4.2 с LD_PRELOAD три запуска одинаковы и совпадают с эталоном" t4_preload
check "4.3 без LD_PRELOAD запуски различаются, формат как в эталоне" t4_plain
check "4.4 fakerand.so загружается раньше libc, без LD_PRELOAD его нет" t4_order
check "4.5 статический файл подмене не подвержен" t4_static

# ---------- задания 5-6: mvfile и внедрение ошибок ----------
t5_move() {
    seq 1 4000 > "$WORK/t/a" && cp "$WORK/t/a" "$WORK/t/orig" &&
    ./mvfile "$WORK/t/a" "$WORK/t/b" && [ ! -e "$WORK/t/a" ] && cmp "$WORK/t/orig" "$WORK/t/b"
}
t5_codes() {
    ./mvfile; [ $? -eq 1 ] || return 1
    ./mvfile "$WORK/t/none" "$WORK/t/x"; [ $? -eq 2 ] || return 1
    ./mvfile "$WORK/t/b" "$WORK/t/nodir/x"; [ $? -eq 3 ] && [ -e "$WORK/t/b" ]
}
t6_read() {
    seq 1 4000 > "$WORK/t/r"
    strace -qq -o /dev/null -e inject=read:error=EIO:when=2 ./mvfile "$WORK/t/r" "$WORK/t/r2" 2> "$WORK/t/rerr"
    [ $? -eq 4 ] && grep -q 'read .*Input/output error' "$WORK/t/rerr" &&
    [ -e "$WORK/t/r" ] && [ ! -e "$WORK/t/r2" ]
}
t6_loader() {
    strace -qq -o /dev/null -e inject=read:error=EIO:when=1 ./mvfile "$WORK/t/r" "$WORK/t/r2" 2>/dev/null
    [ $? -eq 127 ] &&
    [ "$(strace -e trace=read,close ./mvfile 2>&1 | sed -n '/^read/p;/^close/p' | head -3 | cut -c1-5 | tr -d '(\n')" = closereadclose ]
}
t6_when() {
    strace -qq -o /dev/null -e inject=lseek:signal=SIGUSR1:when=2 ./fops "$WORK/t/w1" 4 &&
    strace -qq -o /dev/null -e inject=lseek:signal=SIGUSR1:when=2+ ./fops "$WORK/t/w2" 4 &&
    [ "$(grep -c SIGUSR1 "$WORK/t/w1")" -eq 1 ] && [ "$(grep -c SIGUSR1 "$WORK/t/w2")" -eq 3 ]
}
t6_nodelete() {
    touch "$WORK/t/keep.txt" "$WORK/t/other.txt"
    LD_PRELOAD=./nodelete.so rm -f "$WORK/t/keep.txt" "$WORK/t/other.txt"
    [ -e "$WORK/t/keep.txt" ] && [ ! -e "$WORK/t/other.txt" ]
}
t6_faultcheck() { make -s faultcheck TESTDIR="$EXP"; }
t7_check() { make -s check TESTDIR="$EXP"; }
check "5.1 успешный перенос: исходного файла нет, содержимое совпадает" t5_move
check "5.2 коды 1/2/3: параметры, исходный файл, целевой файл" t5_codes
check "6.1 ошибка read (when=2): код 4, диагностика, файлы как были" t6_read
check "6.2 when=1 попадает в загрузчик (код 127): close, read, close до main" t6_loader
check "6.3 when=2 - один сигнал, when=2+ - сигнал при каждом вызове" t6_when
check "6.4 nodelete.so: keep.txt сохранён, other.txt удалён" t6_nodelete
check "6.5 make faultcheck: 12 ситуаций совпадают с эталоном" t6_faultcheck

# ---------- задание 7: fops, цель check, пакет ----------
check "7.1 make check: 4 теста fops совпадают с эталонами" t7_check
t7_broken() {
    mkdir "$WORK/bad" && cp "$EXP"/* "$WORK/bad/" &&
    sed -i 's/SIGUSR1/SIGUSR9/' "$WORK/bad/fops-signals.txt" &&
    ! make -s check TESTDIR="$WORK/bad"
}
check "7.2 испорченный эталон: make check завершается с ошибкой" t7_broken
t7_log() {
    grep -q 'make check faultcheck' "$LOGS/07-gear-hsh.log" &&
    [ "$(grep -c '^PASS' "$LOGS/07-gear-hsh.log")" -eq 5 ] &&
    grep -q "Wrote: .*/$PKG.x86_64.rpm" "$LOGS/07-gear-hsh.log"
}
t7_nostrace() {
    grep -q 'strace: .*not found\|strace: command not found\|strace: Команда не найдена' "$LOGS/07-no-strace.log" &&
    grep -q 'error: Bad exit status from .*(%check)' "$LOGS/07-no-strace.log"
}
t7_badexp() { grep -q 'error: Bad exit status from .*(%check)' "$LOGS/07-bad-expected.log"; }
check "7.3 журнал сборки: %check вызывает make check faultcheck, 5 PASS" t7_log
check "7.4 без BuildRequires: strace сборка прерывается в %check" t7_nostrace
check "7.5 испорченный эталон в пакете прерывает сборку" t7_badexp
if timeout 30 git ls-remote "$GEAR_URL" >/dev/null 2>&1; then
    t7_gear() {
        git clone -q "$GEAR_URL" "$WORK/gear" &&
        [ "$(cat "$WORK/gear/.gear/rules")" = 'tar: . name=@name@-@version@' ] &&
        grep -q '^BuildRequires: strace' "$WORK/gear/dzhakishev-mvfile.spec" &&
        grep -A1 '^%check' "$WORK/gear/dzhakishev-mvfile.spec" | grep -q 'make check faultcheck' &&
        git -C "$WORK/gear" rev-parse -q --verify refs/tags/1.0-alt1 &&
        diff -r "$WORK/gear/tests" "$EXP" -x 'rnd-*'
    }
    check "7.6 gear-репозиторий: rules, BuildRequires, %check, тег, эталоны" t7_gear
else
    skip "7.6 gear-репозиторий" "нет доступа к $GEAR_URL"
fi
R="$HASHER_DIR/repo/x86_64/RPMS.hasher"
if [ -f "$R/$PKG.x86_64.rpm" ]; then
    t7_files() { [ "$(rpm -qpl "$R/$PKG.x86_64.rpm")" = "$(printf '/usr/bin/fops\n/usr/bin/mvfile')" ]; }
    t7_req() { rpm -qp --qf '[%{REQUIRENAME}\n]' "$HASHER_DIR/repo/SRPMS.hasher/$PKG.src.rpm" | grep -qx strace; }
    check "7.7 в пакете ровно две программы в /usr/bin" t7_files
    check "7.8 исходный пакет требует strace для сборки" t7_req
else
    skip "7.7-7.8 пакет в окружении hasher" "нет $R/$PKG.x86_64.rpm"
fi

echo
echo "Итого: PASS=$pass FAIL=$fail SKIP=$skip"
[ "$fail" -eq 0 ]
