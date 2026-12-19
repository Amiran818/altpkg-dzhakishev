#!/bin/bash
# Функциональная проверка лабораторной работы 8 (задания 1-7).
# Запуск: bash lab08/check/check-lab08.sh
#
# Проекты keyscan и rhasher копируются во временный каталог, файлы настройки
# порождаются заново (autoreconf -fis). Программа с текстовым интерфейсом
# проверяется в псевдотерминале (script) с программной подачей клавиш
# 'a', F1 (ESC O P), 'q'.
# Отсутствие библиотеки на стенде имитируется переменной кэша autoconf
# (ac_cv_lib_...=no): configure получает отрицательный результат проверки,
# как если бы библиотеки не было; реальные окружения без devel-пакетов
# проверены в hasher (журналы logs/02-hsh-*, logs/06-hsh-*).
# Группы с пропуском (SKIP):
#   пакеты - RPMS_DIR (~/lab08-work/rpms/{on,off}) из сборок в hasher;
#   сеть   - gear-репозиторий GEAR_URL.

set -u

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="$LAB/logs"
RPMS_DIR="${RPMS_DIR:-$HOME/lab08-work/rpms}"
GEAR_URL="${GEAR_URL:-https://github.com/Amiran818/dzhakishev-keyscan.git}"
PKG=dzhakishev-keyscan-1.0-alt1
export LC_ALL=C TERM=xterm

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
K="$WORK/keyscan"
R="$WORK/rhasher"
# только отслеживаемые файлы проектов (без порождённых)
if git -C "$LAB" rev-parse --git-dir >/dev/null 2>&1; then
    (cd "$LAB" && git ls-files keyscan rhasher | tar -cf - -T -) | tar -xf - -C "$WORK"
else
    cp -r "$LAB/keyscan" "$LAB/rhasher" "$WORK/"
fi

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

for t in autoreconf autoscan script make gcc; do
    command -v $t >/dev/null || { echo "FAIL  нет инструмента $t"; exit 1; }
done

# сеанс программы с текстовым интерфейсом: клавиши a, F1, q
session() {         # session ПРОГРАММА ПРОТОКОЛ -> строки "margin..", "name ..", "exit by .."
    printf 'a\033OPq' | script -qec "$1" "$2" >/dev/null 2>&1
    grep -ao 'margin [0-9]*, keypad o[nf]*\|name [^ ]*\|exit by [A-Za-z]*' "$2" |
        sed 's/\x1b.*//' | sort -u | tr '\n' ';'
}

# ---------- задание 1: ручная сборка и заготовка профиля ----------
t1_manual() {
    gcc -DUSE_KEYPAD -o "$WORK/ks-on" "$K/keyscan.c" -lncursesw &&
    gcc -o "$WORK/ks-off" "$K/keyscan.c" -lncursesw &&
    [ "$(session "$WORK/ks-on" "$WORK/s1")" = 'exit by q;margin 2, keypad on;name KEY_F(1);name a;' ] &&
    [ "$(session "$WORK/ks-off" "$WORK/s2")" = 'exit by ESC;margin 2, keypad off;name a;' ]
}
t1_notty() {
    local msg
    msg=$("$WORK/ks-off" < /dev/null 2>&1)
    [ $? -ne 0 ] && [[ $msg == *"standard input is not a terminal"* ]]
}
t1_autoscan() {
    mkdir "$WORK/scan" && cp "$K/keyscan.c" "$WORK/scan/" &&
    (cd "$WORK/scan" && autoscan) &&
    grep -q '^AC_PROG_CC' "$WORK/scan/configure.scan" &&
    grep -q '^AC_CHECK_HEADERS(\[unistd.h\])' "$WORK/scan/configure.scan" &&
    grep -q '^AC_INIT(\[FULL-PACKAGE-NAME\]' "$WORK/scan/configure.scan"
}
t1_ratio() {
    (cd "$K" && autoreconf -fis) &&
    [ "$(wc -l < "$K/configure")" -ge $((100 * $(wc -l < "$K/configure.ac"))) ]
}
check "1.1 ручная сборка: с keypad F1 -> KEY_F(1), без keypad выход по ESC" t1_manual
check "1.2 без терминала на stdin: диагностика и ненулевой код" t1_notty
check "1.3 autoscan: заготовка с AC_PROG_CC и проверкой unistd.h" t1_autoscan
check "1.4 configure длиннее configure.ac не менее чем в 100 раз" t1_ratio

# ---------- задание 2: проверки библиотек и заголовочных файлов ----------
cd "$K" || exit 1
t2_required() {
    local out
    out=$(ac_cv_lib_ncursesw_initscr=no ./configure 2>&1)
    [ $? -ne 0 ] && [[ $out == *"library ncursesw not found: install libncursesw-devel"* ]]
}
t2_optional() {
    ./configure > "$WORK/cfg.txt" 2>&1 &&
    grep -q 'checking for initscr in -lncursesw... yes' "$WORK/cfg.txt" &&
    grep -q 'checking for dzh_nosuch_func in -ldzhnosuch... no' "$WORK/cfg.txt" &&
    grep -q 'checking for ncurses.h... yes' "$WORK/cfg.txt"
}
t2_log() {
    grep -q 'conftest.c -ldzhnosuch' config.log &&
    grep -q '^| return dzh_nosuch_func ();' config.log
}
t2_link() { make 2>&1 | grep -E '^gcc .*-o keyscan .*-lncursesw'; }
check "2.1 нет ncursesw: configure прерывается с заданным сообщением" t2_required
check "2.2 есть ncursesw: код 0, необязательная проверка - no" t2_optional
check "2.3 config.log: временная программа и её компоновка" t2_log
check "2.4 -lncursesw попадает в команду компоновки" t2_link

# ---------- задание 3: config.h и параметры сборки ----------
t3_help() {
    ./configure --help > "$WORK/help.txt" &&
    grep -q -- '--disable-keypad .*do not decode function key sequences' "$WORK/help.txt" &&
    grep -q -- '--enable-margin=N .*window margin from screen edge' "$WORK/help.txt"
}
t3_switch() {
    ./configure -q && cp config.h "$WORK/on.h" &&
    ./configure -q --disable-keypad && cp config.h "$WORK/off.h" &&
    grep -qx '#define USE_KEYPAD 1' "$WORK/on.h" &&
    grep -qx '/\* #undef USE_KEYPAD \*/' "$WORK/off.h" &&
    [ "$(diff "$WORK/on.h" "$WORK/off.h" | grep -c '^[<>]')" -eq 2 ]
}
t3_value() {
    ./configure -q --enable-margin=7 && grep -qx '#define MARGIN 7' config.h &&
    ./configure -q --enable-margin=3 && grep -qx '#define MARGIN 3' config.h &&
    ! ./configure -q --enable-margin=abc
}
t3_build() {
    ./configure -q && make -s clean && make -s && cp keyscan "$WORK/ks-def" &&
    ./configure -q --disable-keypad --enable-margin=5 && make -s clean &&
    ! make V=1 2>&1 | grep -q -- '-DUSE_KEYPAD\|-DMARGIN' &&
    [ "$(session "$WORK/ks-def" "$WORK/s3")" = 'exit by q;margin 2, keypad on;name KEY_F(1);name a;' ] &&
    [ "$(session ./keyscan "$WORK/s4")" = 'exit by ESC;margin 5, keypad off;name a;' ]
}
check "3.1 справка configure: --disable-keypad и --enable-margin=N" t3_help
check "3.2 переключатель: USE_KEYPAD определён / оставлен неопределённым" t3_switch
check "3.3 значение отступа попадает в config.h без изменений (7 и 3)" t3_value
check "3.4 сборка без -D ведёт себя по параметрам конфигурации" t3_build

# ---------- задание 4: automake и тесты ----------
t4_order() {
    [ "$(autoreconf -fisv 2>&1 | sed -n 's/.*running: \([^ ]*\).*/\1/p' | sed 's/-2.71//; s|.*/||' |
         tr '\n' ' ')" = 'aclocal autoconf autoheader automake ' ]
}
t4_check() {
    ./configure -q && make -s check > "$WORK/chk.txt" 2>&1 &&
    grep -qx '# TOTAL: 1' "$WORK/chk.txt" && grep -qx '# PASS:  1' "$WORK/chk.txt" &&
    grep -qx '# FAIL:  0' "$WORK/chk.txt"
}
t4_broken() {
    cp tests/notty.sh "$WORK/notty.bak" &&
    sed -i 's/is not a terminal/is not a tty/' tests/notty.sh &&
    ! make -s check > "$WORK/chk2.txt" 2>&1 &&
    grep -qx '# FAIL:  1' "$WORK/chk2.txt" &&
    cp "$WORK/notty.bak" tests/notty.sh && make -s check > /dev/null 2>&1
}
t4_notests() {
    mkdir "$WORK/nt" && cp keyscan.c configure.ac "$WORK/nt/" &&
    sed '/^TESTS/d; /^EXTRA_DIST/d' Makefile.am > "$WORK/nt/Makefile.am" &&
    (cd "$WORK/nt" && autoreconf -fis && ./configure -q && make -s &&
     make check > out.txt 2>&1) &&
    ! grep -q 'TOTAL' "$WORK/nt/out.txt" && [ ! -e "$WORK/nt/test-suite.log" ]
}
check "4.1 autoreconf -fisv: aclocal, autoconf, autoheader, automake" t4_order
check "4.2 make check: TOTAL 1, PASS 1, FAIL 0" t4_check
check "4.3 изменённое ожидаемое сообщение: FAIL и ненулевой код" t4_broken
check "4.4 без TESTS цель check тестов не выполняет" t4_notests

# ---------- задание 5: сборка в отдельном дереве ----------
make -s distclean >/dev/null 2>&1
t5_vpath() {
    ls -A > "$WORK/before.txt" &&
    mkdir "$WORK/b1" && (cd "$WORK/b1" && "$K/configure" -q && make -s && make -s check) &&
    ls -A > "$WORK/after.txt" && diff "$WORK/before.txt" "$WORK/after.txt"
}
t5_include() { (cd "$WORK/b1" && make -s clean && make V=1 2>&1) | grep -q -- "-I$K "; }
t5_rebuild() {
    rm -rf "$WORK/b1" && mkdir "$WORK/b2" && (cd "$WORK/b2" && "$K/configure" -q && make -s)
}
t5_ignore() {
    git clone -q "$LAB/.." "$WORK/clone" &&
    (cd "$WORK/clone/lab08/keyscan" && autoreconf -fis && ./configure -q && make -s &&
     cd ../rhasher && autoreconf -fis) &&
    [ -z "$(git -C "$WORK/clone" status --porcelain)" ] &&
    [ -n "$(git -C "$WORK/clone" status --porcelain --ignored lab08)" ]
}
check "5.1 после сборки в отдельном каталоге исходный каталог не изменился" t5_vpath
check "5.2 в отдельном дереве компилятору передаётся -I каталога исходников" t5_include
check "5.3 после удаления каталога сборки повторная сборка успешна" t5_rebuild
if git -C "$LAB" rev-parse --git-dir >/dev/null 2>&1; then
    check "5.4 в клоне после порождения все новые файлы покрыты .gitignore" t5_ignore
else
    skip "5.4 исключения .gitignore" "сценарий запущен не из git-репозитория"
fi

# ---------- задание 6: rhasher ----------
cd "$R" || exit 1
(autoreconf -fis && ./configure -q) >/dev/null 2>&1
t6_tests() {
    make -s check > "$WORK/rchk.txt" 2>&1 &&
    grep -q '^PASS: tests/hashes.sh' "$WORK/rchk.txt" && grep -q '^PASS: tests/pipe.sh' "$WORK/rchk.txt"
}
t6_values() {
    local f=tests/sample.txt
    [ "$(printf 'md5 %s\nsha1 %s\nsha256 %s\n' $f $f $f | ./rhasher)" = \
      "$(md5sum < $f | cut -d' ' -f1; sha1sum < $f | cut -d' ' -f1; sha256sum < $f | cut -d' ' -f1)" ] &&
    [ "$(printf 'MD5 "abc\n' | ./rhasher)" = "$(printf abc | md5sum | cut -c1-32 | tr -d '\n' |
         sed 's/../\\x&/g' | xargs -0 printf '%b' | base64)" ]
}
t6_pipe() {
    (cd tests && ../rhasher < commands.txt > "$WORK/p.out" 2> "$WORK/p.err") &&
    diff "$WORK/p.out" tests/expected.txt && [ "$(wc -l < "$WORK/p.err")" -eq 3 ]
}
t6_required() {
    local out
    out=$(ac_cv_lib_rhash_rhash_msg=no ./configure 2>&1)
    [ $? -ne 0 ] && [[ $out == *"library rhash not found"* ]]
}
t6_optional() {
    ac_cv_lib_readline_readline=no ./configure -q && ! grep -q '#define HAVE_LIBREADLINE' config.h &&
    make -s clean && make -s && ! ldd ./rhasher | grep -q readline && make -s check
}
t6_without() {
    ./configure -q && make -s clean && make -s && ldd ./rhasher | grep -q libreadline &&
    ./configure -q --without-readline && make -s clean && make -s &&
    ! ldd ./rhasher | grep -q readline && ldd ./rhasher | grep -q librhash
}
t6_pkgconfig() {
    ./configure -q && local libs
    libs=$(sed -n 's/^LIBS = //p' Makefile)
    [[ " $libs " == *" $(pkg-config --libs readline | xargs) "* ]] &&
    [[ " $libs " == *" $(PKG_CONFIG_PATH="$R/pkgconfig" pkg-config --libs librhash | xargs) "* ]]
}
check "6.1 make check: hashes.sh и pipe.sh пройдены" t6_tests
check "6.2 md5/sha1/sha256 и base64 совпадают со штатными утилитами" t6_values
check "6.3 команды не с терминала: вывод по эталону, 3 ошибки в stderr" t6_pipe
check "6.4 нет librhash: configure прерывается" t6_required
check "6.5 нет readline: сборка с getline, без libreadline в ldd" t6_optional
check "6.6 --without-readline при наличии библиотеки: её нет в ldd" t6_without
check "6.7 pkg-config --libs readline/librhash совпадают с LIBS сборки" t6_pkgconfig

# ---------- журналы hasher (задания 2, 6, 7) ----------
t2_hsh() {
    grep -q 'rc=1' "$LOGS/02-hsh-without.txt" && grep -q 'library ncursesw not found' "$LOGS/02-hsh-without.txt" &&
    grep -q 'rc=0' "$LOGS/02-hsh-with.txt" && grep -q -- '-lncursesw' "$LOGS/02-hsh-with.txt"
}
t6_hsh() {
    grep -q 'rc=1' "$LOGS/06-hsh-norhash.txt" &&
    grep -q 'readline in -lreadline... no' "$LOGS/06-hsh-noreadline.txt" &&
    grep -q 'make check: rc=0' "$LOGS/06-hsh-noreadline.txt" &&
    ! grep -q 'libreadline.so' "$LOGS/06-hsh-noreadline.txt" &&
    grep -q 'libreadline.so' "$LOGS/06-hsh-both.txt"
}
t7_macros() {
    local l="$LOGS/07-gear-hsh.log"
    grep -q '^+ autoreconf -fisv' "$l" &&
    grep -E '^\+ \./configure .*--prefix=/usr .*--libdir=/usr/lib64 .*--enable-keypad --enable-margin=2' "$l" &&
    grep -q 'checking for initscr in -lncursesw... yes' "$l" &&
    grep -qx '# FAIL:  0' "$l" && grep -q "Wrote: .*/$PKG.x86_64.rpm" "$l"
}
t7_switch() {
    grep -q -- '--disable-keypad --enable-margin=2' "$LOGS/07-gear-hsh-nokeypad.log" &&
    grep -qx '# FAIL:  0' "$LOGS/07-gear-hsh-nokeypad.log"
}
t7_sessions() {
    grep -aq 'name KEY_F(1)' "$LOGS/07-keypad-on.typescript" &&
    grep -aq 'exit by ESC' "$LOGS/07-keypad-off.typescript" &&
    ! grep -aq 'KEY_F' "$LOGS/07-keypad-off.typescript"
}
check "2.5 hasher: без libncursesw-devel отказ, с ним сборка" t2_hsh
check "6.8 hasher: без librhash-devel отказ, без readline-devel сборка" t6_hsh
check "7.1 журнал сборки: %autoreconf, %configure, проверки, тесты" t7_macros
check "7.2 сборка с --disable keypad без правки spec-файла" t7_switch
check "7.3 установленные варианты различаются поведением на F1" t7_sessions

if [ -f "$RPMS_DIR/on/$PKG.x86_64.rpm" ] && [ -f "$RPMS_DIR/off/$PKG.x86_64.rpm" ]; then
    t7_rpms() {
        [ "$(rpm -qpl "$RPMS_DIR/on/$PKG.x86_64.rpm")" = /usr/bin/keyscan ] &&
        ! cmp -s "$RPMS_DIR/on/$PKG.x86_64.rpm" "$RPMS_DIR/off/$PKG.x86_64.rpm"
    }
    check "7.4 два варианта пакета: /usr/bin/keyscan, содержимое различно" t7_rpms
else
    skip "7.4 пакеты двух вариантов" "нет $RPMS_DIR/{on,off}/$PKG.x86_64.rpm"
fi
if timeout 30 git ls-remote "$GEAR_URL" >/dev/null 2>&1; then
    t7_gear() {
        git clone -q "$GEAR_URL" "$WORK/gear" &&
        [ "$(cat "$WORK/gear/.gear/rules")" = 'tar: . name=@name@-@version@' ] &&
        grep -qx '%def_enable keypad' "$WORK/gear/dzhakishev-keyscan.spec" &&
        grep -qx '%configure %{subst_enable keypad} --enable-margin=2' "$WORK/gear/dzhakishev-keyscan.spec" &&
        grep -qx 'BuildRequires: libncursesw-devel' "$WORK/gear/dzhakishev-keyscan.spec" &&
        git -C "$WORK/gear" rev-parse -q --verify refs/tags/1.0-alt1 &&
        ! git -C "$WORK/gear" ls-files | grep -qE '(^|/)(configure|Makefile\.in|config\.h\.in|aclocal\.m4)$'
    }
    check "7.5 gear-репозиторий: макросы, переключатель, без порождённых файлов" t7_gear
else
    skip "7.5 gear-репозиторий" "нет доступа к $GEAR_URL"
fi

echo
echo "Итого: PASS=$pass FAIL=$fail SKIP=$skip"
[ "$fail" -eq 0 ]
