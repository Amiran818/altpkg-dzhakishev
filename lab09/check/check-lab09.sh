#!/bin/bash
# Функциональная проверка лабораторной работы 9 (задания 1-7).
# Запуск: bash lab09/check/check-lab09.sh
#
# Отслеживаемые файлы проекта копируются во временный каталог; программа
# собирается заново вручную (Makefile.manual) и средствами autotools.
# Сообщения инструментов разбираются в локали C (LC_ALL=C), а программа
# запускается с явно заданным языком сообщений (функция msgs), поэтому
# результат не зависит от настроек локали стенда.
# Состояния исходного текста и перевода до задания 4 и программа задания 1
# хранятся в check/data, эталонные выводы - в check/expected.
# Группы с пропуском (SKIP):
#   пакеты  - RPMS_DIR (~/lab09-work/rpms/{on,off}) из сборок в hasher;
#   hasher  - HSH_DIR (~/hasher-lab09) с установленным glibc-locales;
#   сеть    - gear-репозиторий GEAR_URL.

set -u

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="$LAB/logs"
DATA="$LAB/check/data"
EXP="$LAB/check/expected"
RPMS_DIR="${RPMS_DIR:-$HOME/lab09-work/rpms}"
HSH_DIR="${HSH_DIR:-$HOME/hasher-lab09}"
GEAR_URL="${GEAR_URL:-https://github.com/Amiran818/dzhakishev-i18n.git}"
PKG=dzhakishev-i18n-1.0-alt1
NUMS="0 1 2 4 5 11 12 14 21 22 25 101 111 1000"
unset LANGUAGE LANG LC_CTYPE LC_MESSAGES LC_COLLATE LC_TIME LC_NUMERIC
export LC_ALL=C

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
P="$WORK/p"                 # копия проекта
mkdir -p "$P"
# только отслеживаемые файлы проекта (без порождённых)
if git -C "$LAB" rev-parse --git-dir >/dev/null 2>&1; then
    (cd "$LAB" && git ls-files configure.ac Makefile.am Makefile.manual src po | tar -cf - -T -) |
        tar -xf - -C "$P"
else
    cp -r "$LAB/configure.ac" "$LAB/Makefile.am" "$LAB/Makefile.manual" "$LAB/src" "$LAB/po" "$P/"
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

for t in locale gcc make xgettext msginit msgmerge msgfmt msgattrib strace autoreconf autopoint; do
    command -v $t >/dev/null || { echo "FAIL  нет инструмента $t"; exit 1; }
done

# запуск с заданным языком сообщений: msgs LC_MESSAGES программа [аргументы]
msgs() {
    local l="$1"
    shift
    env -u LC_ALL LANG=C.UTF-8 LC_MESSAGES="$l" "$@"
}
# компиляция с явно заданными доменом и каталогом: build ИСХОДНИК ВЫХОД КАТАЛОГ
build() {
    gcc -Wall -DPACKAGE='"dzhello"' -DLOCALEDIR="\"$3\"" -o "$2" "$1"
}

# ---------- задание 1: локаль и её категории ----------
t1_categories() {
    local c
    for c in CTYPE NUMERIC TIME COLLATE MONETARY MESSAGES PAPER NAME ADDRESS TELEPHONE MEASUREMENT IDENTIFICATION; do
        locale | grep -q "^LC_$c=" || return 1
    done
    grep -q '^LC_MESSAGES=' "$LOGS/01-locale.txt"
}
t1_locales() {
    locale -a > "$WORK/la"
    grep -qx 'C.utf8' "$WORK/la" && grep -qx 'ru_RU.utf8' "$WORK/la" && grep -qx 'de_DE.utf8' "$WORK/la" &&
    [ "$(rpm -qf --qf '%{NAME}\n' /usr/lib/locale/ru_RU.utf8)" = glibc-locales ]
}
t1_collate() {
    local a b
    a=$(printf 'b\nB\na\nA\n' | env -u LC_ALL LC_COLLATE=C sort | tr -d '\n')
    b=$(printf 'b\nB\na\nA\n' | env -u LC_ALL LC_COLLATE=ru_RU.UTF-8 sort | tr -d '\n')
    [ "$a" = ABab ] && [ "$b" = aAbB ]
}
t1_plain() {
    gcc -Wall -o "$WORK/plain" "$DATA/dzhello-plain.c" &&
    msgs C "$WORK/plain" > "$WORK/pl1" && msgs ru_RU.UTF-8 "$WORK/plain" > "$WORK/pl2" &&
    msgs de_DE.UTF-8 "$WORK/plain" > "$WORK/pl3" &&
    diff "$WORK/pl1" "$WORK/pl2" && diff "$WORK/pl1" "$WORK/pl3" && diff "$WORK/pl1" "$EXP/plain.txt"
}
check "1.1 категории локали: 12 категорий LC_*, есть LC_MESSAGES" t1_categories
check "1.2 локали C.utf8, ru_RU.utf8, de_DE.utf8 из пакета glibc-locales" t1_locales
check "1.3 sort: порядок при LC_COLLATE=C и ru_RU.UTF-8 различается" t1_collate
check "1.4 программа без i18n: вывод при трёх LC_MESSAGES одинаков" t1_plain

# ---------- задание 2: интернационализация ----------
t2_macros() {
    ! grep -q '"dzhello"' "$P/src/dzhello.c" &&
    ! grep -q '"/usr/share/locale' "$P/src/dzhello.c" &&
    grep -q 'bindtextdomain(PACKAGE, LOCALEDIR)' "$P/src/dzhello.c" &&
    grep -q 'textdomain(PACKAGE)' "$P/src/dzhello.c" &&
    grep -q 'setlocale(LC_ALL, "")' "$P/src/dzhello.c" &&
    ! gcc -o "$WORK/nodef" "$P/src/dzhello.c"
}
# шаблон поиска: КАТАЛОГ/{ru_RU.UTF-8,ru_RU.utf8,ru_RU,ru.UTF-8,ru.utf8,ru}/LC_MESSAGES/dzhello.mo
lookup() {          # lookup КАТАЛОГ ПРОТОКОЛ -> 0, если проверены все 6 путей и все с ENOENT
    local d="$1" t="$2" v
    for v in ru_RU.UTF-8 ru_RU.utf8 ru_RU ru.UTF-8 ru.utf8 ru; do
        grep -F "\"$d/$v/LC_MESSAGES/dzhello.mo\"" "$t" | grep -q ENOENT || return 1
    done
    [ "$(grep -c 'dzhello\.mo' "$t")" -eq 6 ] && [ "$(grep 'dzhello\.mo' "$t" | grep -vc ENOENT)" -eq 0 ]
}
t2_strace() {
    build "$P/src/dzhello.c" "$WORK/d1" "$WORK/dir1" && build "$P/src/dzhello.c" "$WORK/d2" "$WORK/dir2" &&
    msgs ru_RU.UTF-8 strace -e trace=openat -o "$WORK/s1" "$WORK/d1" &&
    msgs ru_RU.UTF-8 strace -e trace=openat -o "$WORK/s2" "$WORK/d2" &&
    lookup "$WORK/dir1" "$WORK/s1" && lookup "$WORK/dir2" "$WORK/s2"
}
t2_logs() {
    lookup /usr/share/locale "$LOGS/02-strace-usr.txt" &&
    lookup "$(sed -n 's|.*"\(/[^"]*\)/ru_RU.UTF-8/LC_MESSAGES/dzhello.mo".*|\1|p' "$LOGS/02-strace-local.txt")" \
        "$LOGS/02-strace-local.txt" &&
    grep -q '/lab09/locale/ru/LC_MESSAGES/dzhello.mo' "$LOGS/02-strace-local.txt"
}
t2_same() {
    local l
    for l in C ru_RU.UTF-8 de_DE.UTF-8; do
        msgs $l "$WORK/d1" $NUMS > "$WORK/o-$l" || return 1
    done
    diff "$WORK/o-C" "$WORK/o-ru_RU.UTF-8" && diff "$WORK/o-C" "$WORK/o-de_DE.UTF-8" && diff "$WORK/o-C" "$EXP/c.txt"
}
check "2.1 домен и каталог не заданы в тексте, без -D сборка невозможна" t2_macros
check "2.2 strace: 6 путей поиска .mo, все ENOENT; каталог из -D" t2_strace
check "2.3 протоколы трассировки (logs/02-strace-*): /usr/share/locale и ./locale" t2_logs
check "2.4 без файлов перевода вывод при трёх LC_MESSAGES одинаков" t2_same

# ---------- задание 3: создание перевода ----------
XGT="--keyword=_ --add-comments=TRANSLATORS --from-code=UTF-8 --package-name=dzhello --package-version=1.0"
t3_pot() {
    local wraps entries
    xgettext $XGT -o "$WORK/t.pot" "$P/src/dzhello.c" || return 1
    wraps=$(grep -oE '(^|[^a-z])(_|ngettext)\("' "$P/src/dzhello.c" | wc -l)
    entries=$(($(grep -c '^msgid ' "$WORK/t.pot") - 1))
    [ "$wraps" -eq "$entries" ] && [ "$entries" -ge 5 ] &&
    ! grep -q 'не задан' "$WORK/t.pot" && grep -q '^#\. TRANSLATORS:' "$WORK/t.pot"
}
t3_header() {
    msginit --locale=ru_RU.UTF-8 --no-translator -i "$WORK/t.pot" -o "$WORK/new.po" &&
    diff "$WORK/t.pot" "$WORK/new.po" > "$WORK/hd"
    grep -q '^> "Language: ru\\n"' "$WORK/hd" && grep -q '^> "Plural-Forms: nplurals=3;' "$WORK/hd" &&
    grep -q '^"Language: \\n"' "$WORK/t.pot" && grep -q '^"Plural-Forms: nplurals=INTEGER;' "$WORK/t.pot" &&
    grep -q '^"Language: ru\\n"' "$P/po/ru.po" && grep -q '^"Plural-Forms: nplurals=3;' "$P/po/ru.po"
}
t3_stat() {
    msgfmt --check --statistics -o /dev/null "$P/po/ru.po" 2> "$WORK/st" &&
    grep -qx '[0-9]* translated messages\.' "$WORK/st" &&
    [ -z "$(msgattrib --only-fuzzy --no-obsolete "$P/po/ru.po")" ] &&
    [ -z "$(msgattrib --untranslated --no-obsolete "$P/po/ru.po")" ]
}
t3_run() {
    (cd "$P" && make -f Makefile.manual) > "$WORK/m1" 2>&1 &&
    [ -f "$P/locale/ru/LC_MESSAGES/dzhello.mo" ] &&
    msgs ru_RU.UTF-8 "$P/src/dzhello" $NUMS | diff - "$EXP/ru.txt" &&
    msgs C.UTF-8 "$P/src/dzhello" $NUMS | diff - "$EXP/c.txt"
}
check "3.1 шаблон: записей столько же, сколько обёрток; комментарии есть" t3_pot
check "3.2 файл перевода: Language: ru и nplurals=3 вместо пустых полей шаблона" t3_header
check "3.3 msgfmt --check: ошибок нет, неточных и непереведённых нет" t3_stat
check "3.4 вывод при ru_RU.UTF-8 и C.UTF-8 совпадает с эталонами" t3_run

# ---------- задание 4: обновление перевода ----------
t4_merge() {
    cp "$DATA/ru-t3.po" "$WORK/m.po" &&
    xgettext $XGT -o "$WORK/t4.pot" "$DATA/dzhello-t4.c" &&
    msgmerge --update --previous --backup=none "$WORK/m.po" "$WORK/t4.pot" &&
    msgattrib --only-fuzzy "$WORK/m.po" | grep -q '^msgid "This program demonstrates the translation of messages' &&
    msgattrib --only-fuzzy "$WORK/m.po" | grep -q '^#| msgid "This program demonstrates message translation' &&
    msgattrib --untranslated --no-obsolete "$WORK/m.po" | grep -q '^msgid "Have a nice day' &&
    grep -q '^#~ msgid "Done.\\n"' "$WORK/m.po" && grep -q '^#~ msgstr "Готово.\\n"' "$WORK/m.po"
}
t4_fuzzy() {
    mkdir -p "$WORK/l4/ru/LC_MESSAGES" && build "$DATA/dzhello-t4.c" "$WORK/d4" "$WORK/l4" &&
    msgfmt -o "$WORK/l4/ru/LC_MESSAGES/dzhello.mo" "$WORK/m.po" &&
    msgs ru_RU.UTF-8 "$WORK/d4" > "$WORK/f1" &&
    grep -qx 'This program demonstrates the translation of messages.' "$WORK/f1" &&
    grep -qx 'Привет, мир!' "$WORK/f1" &&
    sed -i '/^#, fuzzy$/d; /^#| msgid/d' "$WORK/m.po" &&
    msgfmt -o "$WORK/l4/ru/LC_MESSAGES/dzhello.mo" "$WORK/m.po" &&
    msgs ru_RU.UTF-8 "$WORK/d4" > "$WORK/f2" &&
    grep -qx 'Эта программа демонстрирует перевод сообщений.' "$WORK/f2"
}
t4_chain() {
    sleep 1 && touch "$P/src/dzhello.c" &&
    (cd "$P" && make -f Makefile.manual) > "$WORK/m2" 2>&1 &&
    [ "$(grep -oE '^(cc|gcc|xgettext|msgmerge|msgfmt) ' "$WORK/m2" | tr -d ' ' | sed 's/^gcc$/cc/' | tr '\n' ' ')" = \
      'cc xgettext msgmerge msgfmt ' ]
}
t4_git() {
    git -C "$LAB" rev-parse --git-dir || return 0
    local f
    f=$(cd "$LAB" && git ls-files)
    grep -qx 'src/dzhello.c' <<< "$f" && grep -qx 'po/ru.po' <<< "$f" &&
    ! grep -qE '\.(pot|mo|gmo|o)$|^src/dzhello$|^configure$|Makefile\.in$|^config\.h|^m4/|^build-aux/|^po/Makefile' <<< "$f"
}
check "4.1 msgmerge: изменённая - fuzzy, новая - пустая, исчезнувшая - #~" t4_merge
check "4.2 fuzzy-перевод не применяется, после снятия пометки - применяется" t4_fuzzy
check "4.3 touch исходника: cc, xgettext, msgmerge, msgfmt по цепочке" t4_chain
check "4.4 в git только исходные файлы цепочки, порождаемые исключены" t4_git

# ---------- задание 5: формы множественного числа ----------
t5_forms() {
    local np plural strs
    np=$(sed -n 's/.*nplurals=\([0-9]*\);.*/\1/p' "$P/po/ru.po")
    plural=$(grep -c '^msgid_plural ' "$P/po/ru.po")
    strs=$(grep -c '^msgstr\[' "$P/po/ru.po")
    [ "$np" = 3 ] && [ "$plural" -ge 1 ] && [ "$strs" -eq $((np * plural)) ] &&
    msgfmt --check -o /dev/null "$P/po/ru.po"
}
t5_values() {
    msgs ru_RU.UTF-8 "$P/src/dzhello" 1 2 4 5 11 12 14 21 22 25 101 111 > "$WORK/v" &&
    for s in 'найден 1 файл' 'найдено 2 файла' 'найдено 4 файла' 'найдено 5 файлов' 'найдено 11 файлов' \
             'найдено 12 файлов' 'найдено 14 файлов' 'найден 21 файл' 'найдено 22 файла' \
             'найдено 25 файлов' 'найден 101 файл' 'найдено 111 файлов'; do
        grep -qx "$s" "$WORK/v" || return 1
    done
}
t5_count() {
    [ "$(msgs C "$P/src/dzhello" $NUMS | grep -oE 'files? found' | sort -u | wc -l)" -eq 2 ] &&
    [ "$(msgs ru_RU.UTF-8 "$P/src/dzhello" $NUMS | grep -oE 'файл[а-я]*$' | sort -u | wc -l)" -eq 3 ]
}
t5_bad() {
    sed '/^msgstr\[2\]/d' "$P/po/ru.po" > "$WORK/bad.po" &&
    ! msgfmt --check -o /dev/null "$WORK/bad.po" 2> "$WORK/bad.err" &&
    grep -q 'plural forms' "$WORK/bad.err"
}
check "5.1 nplurals=3, в записях msgid_plural по 3 варианта перевода" t5_forms
check "5.2 нужная форма для 1,2,4,5,11,12,14,21,22,25,101,111" t5_values
check "5.3 язык исходного текста - 2 формы, русский - 3" t5_count
check "5.4 msgfmt --check отвергает перевод с 2 формами при nplurals=3" t5_bad

# ---------- задание 6: штатная поддержка переводов ----------
(cd "$P" && make -f Makefile.manual clean) >/dev/null 2>&1
I="$WORK/inst"
t6_build() {
    (cd "$P" && autoreconf -fis && ./configure --prefix="$I" --enable-total) > "$WORK/cfg" 2>&1 &&
    (cd "$P" && make) > "$WORK/make" 2>&1 &&
    [ -f "$P/po/ru.gmo" ] && grep -q 'msgfmt -c --statistics' "$WORK/make" &&
    ! grep -qE '^\s*(msgfmt|cc|gcc) .*-DPACKAGE' "$WORK/make"
}
t6_header() {
    grep -qx '#define PACKAGE "dzhello"' "$P/config.h" &&
    grep -qE "^gcc .*-DLOCALEDIR=\\\\\"$I/share/locale\\\\\"" "$WORK/make" &&
    grep -q 'AM_CPPFLAGS = -DLOCALEDIR=\\"$(localedir)\\"' "$P/src/Makefile.am" &&
    grep -q '^AM_GNU_GETTEXT(\[external\])' "$P/configure.ac" &&
    grep -q '^AM_GNU_GETTEXT_REQUIRE_VERSION' "$P/configure.ac"
}
t6_switch() {
    cp "$P/config.h" "$WORK/h-total" &&
    (cd "$P" && ./configure -q --prefix="$I") > /dev/null 2>&1 &&
    cp "$P/config.h" "$WORK/h-default" &&
    [ "$(diff "$WORK/h-default" "$WORK/h-total" | grep '^[<>]' | tr '\n' ';')" = \
      '< /* #undef WITH_TOTAL */;> #define WITH_TOTAL 1;' ]
}
t6_linguas() {
    [ "$(sed -n 's/^ALL_LINGUAS="\(.*\)"/\1/p' "$P/configure.ac" | tr ' ' '\n' | sort | tr '\n' ' ')" = \
      "$(cd "$P/po" && ls *.po | sed 's/\.po$//' | sort | tr '\n' ' ')" ] &&
    [ "$(sed -n 's/^CATALOGS = //p' "$P/po/Makefile" | xargs)" = ru.gmo ]
}
t6_install() {
    (cd "$P" && ./configure -q --prefix="$I" --enable-total && make -s && make -s install) > /dev/null 2>&1 &&
    [ -f "$I/share/locale/ru/LC_MESSAGES/dzhello.mo" ] &&
    msgs ru_RU.UTF-8 "$I/bin/dzhello" 1 2 | diff - "$EXP/ru-total.txt"
}
check "6.1 configure и make: po/ru.gmo формируется автоматически" t6_build
check "6.2 PACKAGE из config.h, LOCALEDIR из localedir в команде gcc" t6_header
check "6.3 --enable-total и без него: config.h различается WITH_TOTAL" t6_switch
check "6.4 ALL_LINGUAS соответствует файлам po/*.po" t6_linguas
check "6.5 make install: .mo в share/locale/ru/LC_MESSAGES, вывод по эталону" t6_install

# ---------- задание 7: пакет (spec и журналы сборки) ----------
SPEC="$LAB/specs/dzhakishev-i18n.spec"
t7_spec() {
    grep -qx '%def_enable total' "$SPEC" && grep -qx '%configure %{subst_enable total}' "$SPEC" &&
    grep -qx '%autoreconf' "$SPEC" && grep -qx '%make_build' "$SPEC" && grep -qx '%makeinstall_std' "$SPEC" &&
    grep -qx '%_datadir/locale/\*/LC_MESSAGES/dzhello.mo' "$SPEC" && grep -qx '%_bindir/dzhello' "$SPEC" &&
    [ "$(cat "$LAB/specs/gear-rules")" = 'tar: . name=@name@-@version@' ]
}
t7_log() {
    local l="$LOGS/07-gear-hsh.log"
    grep -q 'msgmerge --update .*ru.po dzhello.pot' "$l" &&
    grep -q 'msgfmt -c --statistics .*-o ru.gmo' "$l" &&
    grep -q 'ru.1po: [0-9]* translated messages\.$' "$l" &&
    grep -q 'installing ru.gmo as /usr/src/tmp/dzhakishev-i18n-buildroot/usr/share/locale/ru/LC_MESSAGES/dzhello.mo' "$l" &&
    grep -q "Wrote: .*/$PKG.x86_64.rpm" "$l"
}
t7_switch() {
    grep -qE '^\+ \./configure .*--without-included-gettext --enable-total$' "$LOGS/07-gear-hsh.log" &&
    grep -qE '^\+ \./configure .*--without-included-gettext --disable-total$' "$LOGS/07-gear-hsh-nototal.log" &&
    grep -q "Wrote: .*/$PKG.x86_64.rpm" "$LOGS/07-gear-hsh-nototal.log" &&
    diff "$LOGS/07-run-on.txt" "$EXP/hsh-on.txt" && diff "$LOGS/07-run-off.txt" "$EXP/hsh-off.txt" &&
    [ "$(diff "$LOGS/07-run-on.txt" "$LOGS/07-run-off.txt" | grep '^<' | sed 's/[0-9]//g' | sort -u | tr '\n' ';')" = \
      '< Total:  files;< Всего:  файлов;' ]
}
section() {         # section LC_MESSAGES ФАЙЛ - часть вывода hasher для одной локали
    sed -n "/^== LC_MESSAGES=$1\$/,/^== /p" "$2" | grep -v '^== '
}
t7_locales() {
    local f="$LOGS/07-run-on.txt"
    section ru_RU.UTF-8 "$f" | grep -qx 'Привет, мир!' && section ru_RU.UTF-8 "$f" | grep -qx 'Всего: 8 файлов' &&
    section C.UTF-8 "$f" | grep -qx 'Hello, world!' && section de_DE.UTF-8 "$f" | grep -qx 'Hello, world!' &&
    diff <(section C.UTF-8 "$f") <(section de_DE.UTF-8 "$f")
}
t7_owner() {
    grep -qx '/usr/bin/dzhello' "$LOGS/07-hsh-files.txt" &&
    grep -qx '/usr/share/locale/ru/LC_MESSAGES/dzhello.mo' "$LOGS/07-hsh-files.txt" &&
    [ "$(tail -1 "$LOGS/07-hsh-files.txt")" = "$PKG.x86_64" ]
}
check "7.1 spec: переключатель total, %files с шаблоном по языкам" t7_spec
check "7.2 журнал сборки: msgmerge, msgfmt, установка .mo в buildroot" t7_log
check "7.3 --enable/--disable-total без правки spec, вывод различается" t7_switch
check "7.4 hasher: ru - перевод, C и de_DE (без перевода) - исходные строки" t7_locales
check "7.5 rpm -ql/-qf: .mo в /usr/share/locale/ru/LC_MESSAGES, владелец - пакет" t7_owner

# ---------- группа: собранные пакеты ----------
if [ -f "$RPMS_DIR/on/$PKG.x86_64.rpm" ] && [ -f "$RPMS_DIR/off/$PKG.x86_64.rpm" ]; then
    t7_rpms() {
        [ "$(rpm -qpl "$RPMS_DIR/on/$PKG.x86_64.rpm" | tr '\n' ' ')" = \
          '/usr/bin/dzhello /usr/share/locale/ru/LC_MESSAGES/dzhello.mo ' ] &&
        ! cmp -s "$RPMS_DIR/on/$PKG.x86_64.rpm" "$RPMS_DIR/off/$PKG.x86_64.rpm"
    }
    check "7.6 два варианта пакета: dzhello и dzhello.mo, содержимое различно" t7_rpms
else
    skip "7.6 пакеты двух вариантов" "нет $RPMS_DIR/{on,off}/$PKG.x86_64.rpm"
fi

# ---------- группа: изолированное окружение hasher ----------
if command -v hsh-run >/dev/null && [ -d "$HSH_DIR/chroot" ] && [ -f "$RPMS_DIR/on/$PKG.x86_64.rpm" ] &&
   hsh-run "$HSH_DIR" -- locale -a < /dev/null 2>/dev/null | grep -qx ru_RU.utf8; then
    t7_hasher() {
        local v out
        for v in on off; do
            cp "$RPMS_DIR/$v/$PKG.x86_64.rpm" "$HSH_DIR/chroot/.in/" &&
            hsh-run --rooter "$HSH_DIR" -- sh -c \
                "rpm -e dzhakishev-i18n 2>/dev/null; rpm -i /.in/$PKG.x86_64.rpm" < /dev/null || return 1
            out=$(hsh-run "$HSH_DIR" -- sh -c 'for l in ru_RU.UTF-8 C.UTF-8 de_DE.UTF-8; do
                    echo "== LC_MESSAGES=$l"; LANG=C.UTF-8 LC_MESSAGES=$l dzhello 1 2 5; done' < /dev/null)
            [ "$out" = "$(cat "$EXP/hsh-$v.txt")" ] || return 1
        done
        [ "$(hsh-run "$HSH_DIR" -- rpm -qf /usr/share/locale/ru/LC_MESSAGES/dzhello.mo < /dev/null)" = "$PKG.x86_64" ]
    }
    check "7.7 hasher: установка on/off, вывод при 3 локалях по эталону, rpm -qf" t7_hasher
else
    skip "7.7 запуск в hasher" "нет $HSH_DIR с glibc-locales или пакетов"
fi

# ---------- группа: gear-репозиторий ----------
if timeout 30 git ls-remote "$GEAR_URL" >/dev/null 2>&1; then
    t7_gear() {
        git clone -q "$GEAR_URL" "$WORK/gear" &&
        [ "$(cat "$WORK/gear/.gear/rules")" = 'tar: . name=@name@-@version@' ] &&
        diff "$WORK/gear/dzhakishev-i18n.spec" "$SPEC" &&
        git -C "$WORK/gear" rev-parse -q --verify refs/tags/1.0-alt1 &&
        for f in configure.ac Makefile.am src/Makefile.am src/dzhello.c po/POTFILES.in po/Makevars po/ru.po; do
            git -C "$WORK/gear" ls-files --error-unmatch "$f" || return 1
        done &&
        ! git -C "$WORK/gear" ls-files | grep -qE '\.(pot|gmo|mo)$|(^|/)(configure|Makefile\.in|Makefile\.in\.in|config\.h\.in|aclocal\.m4)$'
    }
    check "7.8 gear-репозиторий: spec, правила, тег, без порождённых файлов" t7_gear
else
    skip "7.8 gear-репозиторий" "нет доступа к $GEAR_URL"
fi

echo
echo "Итого: PASS=$pass FAIL=$fail SKIP=$skip"
[ "$fail" -eq 0 ]
