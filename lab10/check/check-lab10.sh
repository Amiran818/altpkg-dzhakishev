#!/bin/bash
# Функциональная проверка лабораторной работы 10 (задания 1-7).
# Запуск: bash lab10/check/check-lab10.sh
#
# Задания 1-5 проверяются на эталонных данных из lab10/patchlab: описания
# различий получаются и накладываются заново во временном каталоге, результат
# сравнивается с сохранёнными файлами. Сообщения patch и git разбираются в
# локали C (LC_ALL=C), поэтому результат не зависит от настроек стенда.
# Задания 6-7 проверяются по spec-файлу, патчам и журналам из lab10/project
# и lab10/logs.
# Группы с пропуском (SKIP):
#   patchutils - нет combinediff/interdiff/rediff/lsdiff/filterdiff;
#   hasher     - HSH_DIR (~/hasher-lab10) с установленным пакетом boxes;
#   сеть       - gear-репозиторий GEAR_URL и архив проекта UPSTREAM_URL;
#   пересборка - только при HSH_REBUILD=1: gear-hsh из свежего клона GEAR_URL
#                в окружении HSH_DIR (несколько минут).

set -u

LAB="$(cd "$(dirname "$0")/.." && pwd)"
PL="$LAB/patchlab"
PRJ="$LAB/project"
LOGS="$LAB/logs"
HSH_DIR="${HSH_DIR:-$HOME/hasher-lab10}"
GEAR_URL="${GEAR_URL:-https://github.com/Amiran818/dzhakishev-boxes.git}"
UPSTREAM_URL="${UPSTREAM_URL:-https://github.com/ascii-boxes/boxes/archive/refs/tags/v2.3.2.tar.gz}"
UPSTREAM_SHA256=9318ef65f555ee3d893176349a4219f1f1260ce24d4100aeb667a546f61fc183
unset LANGUAGE LANG LC_CTYPE LC_MESSAGES LC_COLLATE LC_TIME LC_NUMERIC
export LC_ALL=C

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
skip=0

check() {
    local name="$1"
    shift
    if (cd "$WORK" && "$@") >/dev/null 2>&1; then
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

for t in diff cmp patch git gcc sha256sum; do
    command -v $t >/dev/null || { echo "FAIL  нет инструмента $t"; exit 1; }
done

# новый пустой каталог во временном: fresh ИМЯ
fresh() {
    rm -rf "$WORK/$1" && mkdir -p "$WORK/$1" && echo "$WORK/$1"
}
# временный git-репозиторий с исходным состоянием greet: gitrepo ИМЯ ФАЙЛ_greet.c
gitrepo() {
    local d
    d=$(fresh "$1") &&
    cp "$2" "$d/greet.c" && cp "$PL/base/Makefile" "$d/" &&
    git -C "$d" init -q -b master &&
    git -C "$d" config user.name "Check Script" && git -C "$d" config user.email check@localhost &&
    git -C "$d" add . && git -C "$d" commit -qm base && echo "$d"
}

# ---------- задание 1: форматы описания различий ----------
T1="$PL/t1"
t1_formats() {
    cmp "$T1/greet.c.orig" "$PL/base/greet.c" &&
    diff "$T1/greet.c.orig" "$T1/greet.c" | cmp - "$T1/normal.diff" &&
    diff -e "$T1/greet.c.orig" "$T1/greet.c" | cmp - "$T1/ed.diff" &&
    diff -c "$T1/greet.c.orig" "$T1/greet.c" | tail -n +3 | cmp - <(tail -n +3 "$T1/context.diff") &&
    diff -u "$T1/greet.c.orig" "$T1/greet.c" | tail -n +3 | cmp - <(tail -n +3 "$T1/unified.diff") &&
    [ "$(head -1 "$T1/normal.diff")" = 9c9 ] && [ "$(tail -1 "$T1/ed.diff")" = . ] &&
    grep -qx '\*\*\* 6,12 \*\*\*\*' "$T1/context.diff" && grep -qx '@@ -6,7 +6,7 @@' "$T1/unified.diff"
}
t1_apply() {
    cp "$T1/greet.c.orig" work.c && patch -s work.c < "$T1/unified.diff" && cmp work.c "$T1/greet.c"
}
t1_reverse() {
    cp "$T1/greet.c" work.c && patch -s -R work.c < "$T1/unified.diff" && cmp work.c "$PL/base/greet.c"
}
t1_two() {
    [ "$(grep -c '^@@' "$T1/two.diff")" -eq 2 ] &&
    cp "$T1/greet.c.orig" work.c && patch -s work.c < "$T1/two.diff" && cmp work.c "$T1/greet2.c" &&
    [ "$(diff -U13 "$T1/greet.c.orig" "$T1/greet2.c" | grep -c '^@@')" -eq 2 ] &&
    [ "$(diff -U14 "$T1/greet.c.orig" "$T1/greet2.c" | grep -c '^@@')" -eq 1 ]
}
check "1.1 четыре формата diff совпадают с эталоном и различимы по виду" t1_formats
check "1.2 наложение unified.diff даёт изменённый файл (cmp)" t1_apply
check "1.3 обратное наложение (-R) возвращает исходный файл (cmp)" t1_reverse
check "1.4 два удалённых изменения - ровно два блока; при -U14 блоки сливаются" t1_two

# ---------- задание 2: наложение, неточность, отвергнутый фрагмент ----------
T2="$PL/t2"
t2_merge() {
    cat "$T2/fix-c.diff" "$T2/fix-mk.diff" | cmp - "$T2/all.diff" &&
    [ "$(grep -c '^+++ ' "$T2/all.diff")" -eq 2 ] && [ "$(grep -c '^@@' "$T2/all.diff")" -eq 2 ]
}
t2_exact() {
    local d out
    d=$(fresh a0) && cp "$T2/orig/"* "$d/" &&
    out=$(patch --verbose -p1 -d "$d" < "$T2/all.diff") &&
    ! echo "$out" | grep -qE 'fuzz|offset' && diff -r "$d" "$T2/new"
}
t2_fuzz() {
    local d out
    d=$(fresh a1) && cp "$T2/v1/"* "$d/" &&
    out=$(patch --verbose -p1 -d "$d" < "$T2/all.diff") &&
    echo "$out" | grep -qx 'Hunk #1 succeeded at 16 with fuzz 2 (offset 3 lines).' &&
    grep -q 'snprintf(buf, sizeof(buf), "%s", name);' "$d/greet.c" && grep -q 'MAX_NAME + 1' "$d/greet.c" &&
    ! patch -F1 --dry-run -p1 -d "$T2/v1" < "$T2/all.diff" &&
    grep -qx 'Hunk #1 succeeded at 16 with fuzz 2 (offset 3 lines).' "$LOGS/t2-apply-v1.txt"
}
t2_reject() {
    local d rc
    d=$(fresh a2) && cp "$T2/v2/"* "$d/" &&
    { patch -p1 -d "$d" < "$T2/all.diff"; rc=$?; [ $rc -eq 1 ]; } &&
    [ -f "$d/greet.c.rej" ] && grep -q '^+	snprintf' "$d/greet.c.rej" && cmp "$d/Makefile" "$T2/new/Makefile" &&
    sed -i -e 's/strncpy(buf, name, MAX_NAME - 1);/snprintf(buf, sizeof(buf), "%s", name);/' \
           -e '/buf\[sizeof(buf) - 1\] = /d' "$d/greet.c" &&
    cmp "$d/greet.c" "$T2/new/greet.c"
}
t2_dryrun() {
    local d before
    d=$(fresh b) && cp "$T2/orig/"* "$d/" &&
    before=$(sha256sum "$d/greet.c" "$d/Makefile") &&
    patch --dry-run -p1 -d "$d" < "$T2/all.diff" &&
    [ "$(sha256sum "$d/greet.c" "$d/Makefile")" = "$before" ] &&
    patch -s -b -p1 -d "$d" < "$T2/all.diff" &&
    cmp "$d/greet.c.orig" "$T2/orig/greet.c" && cmp "$d/Makefile.orig" "$T2/orig/Makefile" &&
    cmp "$d/greet.c" "$T2/new/greet.c"
}
check "2.1 объединённый патч - простое слияние двух описаний, 2 файла" t2_merge
check "2.2 наложение на неизменённую версию - без неточности и смещения" t2_exact
check "2.3 сдвинутый контекст: fuzz 2, offset 3; с -F1 не накладывается" t2_fuzz
check "2.4 разрушенный контекст: rc=1, .rej; ручная правка даёт ожидаемый файл" t2_reject
check "2.5 --dry-run не меняет файлы (sha256), -b сохраняет копии .orig" t2_dryrun

# ---------- задание 3: операции над патчами (patchutils) ----------
T3="$PL/t3"
if command -v combinediff >/dev/null && command -v interdiff >/dev/null && command -v rediff >/dev/null &&
   command -v lsdiff >/dev/null && command -v filterdiff >/dev/null; then
    # tree ИМЯ ИСХОДНОЕ_ДЕРЕВО ПАТЧ... - копия дерева с последовательно наложенными патчами
    tree() {
        local d src p
        d=$(fresh "$1") && src="$2" && shift 2 && cp "$T3/$src/"* "$d/" &&
        for p in "$@"; do patch -s -p1 -d "$d" < "$T3/$p" || return 1; done
        echo "$d"
    }
    t3_combine() {
        local x y
        combinediff -p1 "$T3/s1.diff" "$T3/s2.diff" | cmp - "$T3/c12.diff" &&
        x=$(tree x s0 c12.diff) && y=$(tree y s0 s1.diff s2.diff) &&
        diff -r "$x" "$y" && diff -r "$x" "$T3/s2"
    }
    t3_combine3() {
        local x
        combinediff -p1 "$T3/c12.diff" "$T3/s3.diff" | cmp - "$T3/c123.diff" &&
        grep -q debug "$T3/s1.diff" && ! grep -q debug "$T3/c123.diff" &&
        x=$(tree x s0 c123.diff) && diff -r "$x" "$T3/s3"
    }
    t3_inter() {
        local x only2
        interdiff -p1 "$T3/s1.diff" "$T3/s2.diff" | cmp - "$T3/inter.diff" &&
        x=$(tree x s1 inter.diff) && only2=$(tree only2 s0 s2.diff) && diff -r "$x" "$only2"
    }
    t3_rediff() {
        local d out rc
        d=$(fresh e) && cp "$T3/s2/"* "$d/" &&
        { out=$(patch -p1 -d "$d" < "$T3/s3-edit.diff" 2>&1); rc=$?; [ $rc -eq 2 ]; } &&
        echo "$out" | grep -q 'malformed patch' &&
        rediff "$T3/s3.diff" "$T3/s3-edit.diff" | cmp - "$T3/s3-fixed.diff" &&
        d=$(fresh f) && cp "$T3/s2/"* "$d/" && patch -p1 -d "$d" < "$T3/s3-fixed.diff" &&
        ! ls "$d"/*.rej && grep -qx 'BINDIR ?= $(PREFIX)/bin' "$d/Makefile" && cmp "$d/greet.c" "$T3/s3/greet.c"
    }
    t3_filter() {
        local x
        [ "$(lsdiff "$T3/c123.diff" | tr '\n' ' ')" = 's2/greet.c s1/Makefile ' ] &&
        filterdiff -i '*/Makefile' "$T3/c123.diff" | cmp - "$T3/mk-only.diff" &&
        [ "$(lsdiff "$T3/mk-only.diff")" = s1/Makefile ] &&
        x=$(tree x s0 mk-only.diff) && cmp "$x/greet.c" "$T3/s0/greet.c" && cmp "$x/Makefile" "$T3/s3/Makefile"
    }
    check "3.1 combinediff s1+s2 == последовательное наложение s1, s2" t3_combine
    check "3.2 combinediff трёх патчей: отменённой строки debug нет, результат == s3" t3_combine3
    check "3.3 interdiff: (s0+s1)+inter == s0+s2" t3_inter
    check "3.4 ручная правка: malformed patch (rc=2); после rediff - наложение без .rej" t3_rediff
    check "3.5 lsdiff - 2 файла; filterdiff выделяет Makefile, меняется только он" t3_filter
else
    for n in 3.1 3.2 3.3 3.4 3.5; do skip "$n операции над патчами" "нет patchutils"; done
fi

# ---------- задание 4: патчи средствами git ----------
T4="$PL/t4"
t4_format() {
    grep -qx 'diff --git a/README b/README' "$T4/git.patch" && grep -qx 'new file mode 100644' "$T4/git.patch" &&
    grep -q '^index ' "$T4/git.patch" && grep -qx -- '--- /dev/null' "$T4/git.patch" &&
    grep -qx '+++ b/greet.c' "$T4/git.patch" &&
    ! grep -qE '^(new file mode|index |diff --git)' "$T4/plain.diff" && grep -qx 'diff -ruN old/README new/README' "$T4/plain.diff" &&
    [ "$(grep '^[-+][^-+]' "$T4/git.patch" | sort)" = "$(grep '^[-+][^-+]' "$T4/plain.diff" | sort)" ]
}
t4_apply() {
    local r
    r=$(gitrepo g "$PL/base/greet.c") &&
    git -C "$r" apply --check "$T4/git.patch" && git -C "$r" apply --index "$T4/git.patch" &&
    [ "$(git -C "$r" diff --cached --name-status | tr '\t\n' ': ')" = 'A:README M:greet.c ' ] &&
    cmp "$r/greet.c" "$PL/t2/new/greet.c" &&
    [ "$(cat "$r/README")" = 'greet - учебная программа для работы с патчами.' ]
}
t4_strict() {
    local r out
    r=$(gitrepo v "$PL/t2/v1/greet.c") &&
    ! git -C "$r" apply --check "$T4/git.patch" &&
    out=$(cd "$r" && patch -p1 --dry-run < "$T4/git.patch") &&
    echo "$out" | grep -qx 'Hunk #1 succeeded at 16 with fuzz 2 (offset 3 lines).'
}
t4_am() {
    local r
    r=$(gitrepo am "$PL/base/greet.c") &&
    git -C "$r" am -q "$T4/series/"*.patch &&
    git -C "$r" log --format='%an <%ae> | %s' HEAD~2..HEAD | cmp - "$T4/am.log" &&
    cmp "$T4/am.log" "$T4/orig.log" &&
    [ "$(git -C "$r" log --format=%an -1)" = 'Amir Dzhakishev' ] &&
    grep -qx 'CFLAGS ?= -O2 -Wall -Wextra' "$r/Makefile" && cmp "$r/greet.c" "$PL/t2/new/greet.c"
}
check "4.1 git-патч: diff --git, index, new file mode, a/ b/; в diff -u их нет" t4_format
check "4.2 git apply --index к исходному состоянию: README добавлен, greet.c изменён" t4_apply
check "4.3 сдвинутый контекст: git apply отклоняет, patch -p1 - с fuzz 2" t4_strict
check "4.4 git am серии format-patch: те же коммиты, авторы и сообщения" t4_am

# ---------- задание 5: патч в структуре пакета ----------
T5="$PL/t5"
t5_spec() {
    local s="$T5/gear/dzhakishev-greet.spec"
    grep -qx 'Patch0: greet-1.0-version.patch' "$s" && grep -qx '%autopatch -p1' "$s" &&
    grep -qx '%_man1dir/greet.1\*' "$s" && grep -qx 'Release: alt2' "$s" &&
    grep -qx 'copy: \*.patch' "$T5/gear/rules" && grep -qx 'tar: v@version@:. name=@name@-@version@' "$T5/gear/rules"
}
t5_strip() {
    local d out
    d=$(fresh p) && cp "$PL/base/"* "$d/" &&
    ! out=$(cd "$d" && patch -p0 --dry-run -f < "$T5/gear/greet-1.0-version.patch" 2>&1) &&
    echo "$out" | grep -q "can't find file to patch" &&
    (cd "$d" && patch -s -p1 < "$T5/gear/greet-1.0-version.patch") &&
    [ -f "$d/version.h" ] && [ -f "$d/greet.1" ] &&
    gcc -O2 -Wall -o "$d/greet" "$d/greet.c" &&
    { "$d/greet" --version; "$d/greet" Amir World; } | cmp - "$T5/expected.txt"
}
t5_log() {
    grep -q "can't find file to patch" "$LOGS/t5-gear-hsh-p0.log" && grep -q '/usr/bin/patch -p0' "$LOGS/t5-gear-hsh-p0.log" &&
    grep -q '/usr/bin/patch -p1' "$LOGS/t5-gear-hsh-p1.log" &&
    for f in Makefile greet.1 greet.c version.h; do grep -qx "patching file $f" "$LOGS/t5-gear-hsh-p1.log" || return 1; done &&
    grep -q 'Wrote: .*/dzhakishev-greet-1.0-alt2.x86_64.rpm' "$LOGS/t5-gear-hsh-p1.log"
}
t5_run() {
    cmp "$LOGS/t5-run-2.txt" "$T5/expected.txt" &&
    [ "$(cat "$LOGS/t5-run-1.txt")" = "$(printf 'Hello, Amir!\nHello, World!')" ]
}
check "5.1 spec: Patch0, %autopatch -p1, страница руководства; правила copy: *.patch" t5_spec
check "5.2 патч не применяется с -p0, применяется с -p1; собранный greet == эталон" t5_strip
check "5.3 журналы: -p0 - can't find file, -p1 - patching file x4 и пакет alt2" t5_log
check "5.4 вывод установленного пакета alt2 совпадает с эталоном" t5_run

# ---------- задание 6: выбор проекта и анализ препятствий ----------
SPEC="$PRJ/gear/boxes.spec"
t6_search() {
    grep -q '^E: ' "$LOGS/t6-search.txt" && grep -qx 'rc=100' "$LOGS/t6-search.txt" &&
    ! grep -qE '^boxes( |$)' "$LOGS/t6-search.txt" &&
    grep -qx 'License: GPL-3.0-only' "$SPEC" &&
    [ "$(cut -d' ' -f1 "$LOGS/t6-sha256.txt")" = "$UPSTREAM_SHA256" ]
}
t6_tries() {
    grep -q 'flex: No such file or directory' "$LOGS/t6-try1.txt" &&
    grep -q 'fatal error: unitypes.h: No such file or directory' "$LOGS/t6-try2.txt" &&
    grep -q 'fatal error: pcre2.h: No such file or directory' "$LOGS/t6-try3.txt" &&
    grep -q 'fatal error: ncurses.h: No such file or directory' "$LOGS/t6-try4.txt" &&
    grep -q "undefined reference to \`uc_is_property_emoji'" "$LOGS/t6-try5.txt" &&
    grep -q "undefined reference to \`uc_is_property_emoji'" "$LOGS/t6-gear-hsh-skeleton.log"
}
t6_breq() {
    local br
    br=$(sed -n 's/^BuildRequires: //p' "$SPEC" | tr ' ' '\n')
    for p in flex bison libunistring-devel libpcre2-devel libncurses-devel xxd terminfo; do
        echo "$br" | grep -qx "$p" || return 1
    done
}
check "6.1 boxes нет в репозитории (rc=100), лицензия GPL-3.0-only, sha256 архива" t6_search
check "6.2 пробная сборка: flex, unitypes.h, pcre2.h, ncurses.h, emoji-функции" t6_tries
check "6.3 BuildRequires покрывают все найденные зависимости и %check" t6_breq

# ---------- задание 7: адаптация, сборка и проверка ----------
t7_spec() {
    local n p
    n=$(grep -c '^Patch[1-4]: boxes-2.3.2-alt-.*\.patch$' "$SPEC") && [ "$n" -eq 4 ] &&
    for p in $(sed -n 's/^Patch[0-9]*: //p' "$SPEC"); do [ -f "$PRJ/gear/$p" ] || return 1; done &&
    grep -qx '%autopatch -p1' "$SPEC" && grep -qx 'make test' "$SPEC" &&
    grep -qx '%config(noreplace) %boxes_config' "$SPEC" && grep -qx '%_man1dir/boxes.1\*' "$SPEC" &&
    grep -q '^\* .* Amir Dzhakishev <dzhakishev@altlinux.org> 2.3.2-alt1$' "$SPEC" &&
    [ "$(cat "$PRJ/gear/rules")" = "$(printf 'tar: v@version@:. name=@name@-@version@\ncopy: *.patch\nspec: boxes.spec')" ]
}
t7_patches() {
    grep -q '^+#if _LIBUNISTRING_VERSION < 0x010000$' "$PRJ/gear/boxes-2.3.2-alt-libunistring-emoji.patch" &&
    grep -q '^+STRIP_BINARY ?= true$' "$PRJ/gear/boxes-2.3.2-alt-strip-optional.patch" &&
    grep -q '^+install: ' "$PRJ/gear/boxes-2.3.2-alt-install-target.patch" &&
    grep -q '^+BOX alt$' "$PRJ/gear/boxes-2.3.2-alt-design-alt.patch"
}
t7_log() {
    local l="$LOGS/t7-gear-hsh.log" i
    for i in 1 2 3 4; do grep -q "^Patch #$i (boxes-2.3.2-alt-" "$l" || return 1; done &&
    ! grep -qiE 'Hunk #[0-9]+ (FAILED|succeeded at .*(fuzz|offset))|\.rej' "$l" &&
    grep -qx '231 tests executed, 231 successful, 0 failed.' "$l" &&
    grep -q 'Wrote: .*/boxes-2.3.2-alt1.x86_64.rpm' "$l"
}
t7_rules() {
    [ ! -s "$LOGS/t7-sisyphus-check.txt" ] &&
    ! grep -v -e 'signature not found' -e 'check-gpg ERROR' "$LOGS/t7-sisyphus-check-all.txt" &&
    [ "$(tr '\n' ' ' < "$LOGS/t7-files.txt")" = '/etc/boxes /etc/boxes/boxes-config /usr/bin/boxes /usr/share/doc/boxes-2.3.2 /usr/share/doc/boxes-2.3.2/README.md /usr/share/man/man1/boxes.1.xz ' ] &&
    grep -q '^libunistring.so.2()(64bit)' "$LOGS/t7-requires.txt" && grep -q '^libpcre2-32.so.0()(64bit)' "$LOGS/t7-requires.txt"
}
t7_install() {
    grep -q 'boxes-2.3.2-alt1 .* installed' "$LOGS/t7-hsh-install.log" &&
    [ "$(grep -c '^PASS ' "$LOGS/t7-boxes-check.txt")" -eq 6 ] && grep -qx 'rc=0' "$LOGS/t7-boxes-check.txt" &&
    sh -n "$PRJ/boxes-check.sh"
}
check "7.1 spec: 4 патча в порядке применения, %check, %config, %changelog" t7_spec
check "7.2 патчи: сборка (emoji, strip), размещение (install), функция (alt)" t7_patches
check "7.3 журнал сборки: 4 патча без fuzz/offset/.rej, тесты 231/231, пакет" t7_log
check "7.4 sisyphus_check без замечаний (кроме подписи), файлы по иерархии" t7_rules
check "7.5 чистое окружение: установка, функциональная проверка 6/6" t7_install

# ---------- группа: изолированное окружение hasher ----------
if command -v hsh-run >/dev/null && [ -d "$HSH_DIR/chroot" ] &&
   hsh-run "$HSH_DIR" -- rpm -q boxes < /dev/null >/dev/null 2>&1; then
    t7_hasher() {
        local out
        hsh-copy --workdir="$HSH_DIR" "$PRJ" /usr/src/lab10-check < /dev/null &&
        out=$(hsh-run "$HSH_DIR" -- sh -c 'cd / && sh /usr/src/lab10-check/boxes-check.sh' < /dev/null) &&
        [ "$(echo "$out" | grep -c '^PASS ')" -eq 6 ] &&
        [ "$(hsh-run "$HSH_DIR" -- rpm -qf /etc/boxes/boxes-config < /dev/null)" = boxes-2.3.2-alt1.x86_64 ]
    }
    check "7.6 hasher: установленный boxes проходит boxes-check.sh, rpm -qf" t7_hasher
else
    skip "7.6 запуск в hasher" "нет $HSH_DIR с установленным boxes"
fi

# ---------- группа: gear-репозиторий и исходный архив проекта ----------
if timeout 30 git ls-remote "$GEAR_URL" >/dev/null 2>&1; then
    t7_gear() {
        local g="$WORK/gear" f
        git clone -q "$GEAR_URL" "$g" &&
        git -C "$g" rev-parse -q --verify refs/tags/v2.3.2 && git -C "$g" rev-parse -q --verify refs/tags/2.3.2-alt1 &&
        diff "$g/boxes.spec" "$SPEC" && diff "$g/.gear/rules" "$PRJ/gear/rules" &&
        for f in "$PRJ/gear/"*.patch; do diff "$f" "$g/$(basename "$f")" || return 1; done &&
        git -C "$g" diff --quiet v2.3.2 HEAD -- . ':!.gear' ':!boxes.spec' ':!*.patch'
    }
    t7_apply() {
        local d out p
        d=$(fresh up) && git -C "$WORK/gear" archive v2.3.2 | tar -x -C "$d" &&
        for p in $(sed -n 's/^Patch[0-9]*: //p' "$SPEC"); do
            out=$(patch -p1 -d "$d" < "$PRJ/gear/$p") || return 1
            ! echo "$out" | grep -qE 'fuzz|offset|FAILED' || return 1
        done &&
        grep -qx 'BOX alt' "$d/boxes-config"
    }
    check "7.7 gear-репозиторий: теги, spec, правила, патчи; авторские файлы не изменены" t7_gear
    check "7.8 патчи накладываются на v2.3.2 по порядку без неточности" t7_apply
    if timeout 60 curl -sSfL -o "$WORK/upstream.tar.gz" "$UPSTREAM_URL" 2>/dev/null; then
        t7_upstream() {
            local d
            [ "$(sha256sum < "$WORK/upstream.tar.gz" | cut -d' ' -f1)" = "$UPSTREAM_SHA256" ] &&
            d=$(fresh tarball) && tar -xzf "$WORK/upstream.tar.gz" -C "$d" --strip-components=1 &&
            t=$(fresh tag) && git -C "$WORK/gear" archive v2.3.2 | tar -x -C "$t" &&
            diff -r "$d" "$t"
        }
        check "7.9 тег v2.3.2 побайтно совпадает с архивом проекта (sha256 архива)" t7_upstream
    else
        skip "7.9 архив проекта" "нет доступа к $UPSTREAM_URL"
    fi
else
    skip "7.7 gear-репозиторий" "нет доступа к $GEAR_URL"
    skip "7.8 наложение патчей на v2.3.2" "нет доступа к $GEAR_URL"
    skip "7.9 архив проекта" "нет доступа к $GEAR_URL"
fi

# ---------- группа: пересборка из свежего клона (по запросу) ----------
if [ "${HSH_REBUILD:-0}" = 1 ] && [ -d "$WORK/gear" ] && command -v gear-hsh >/dev/null; then
    t7_rebuild() {
        local l="$WORK/rebuild.log"
        mkdir -p "$HSH_DIR" &&
        (cd "$WORK/gear" && gear-hsh --lazy-cleanup "$HSH_DIR" < /dev/null > "$l" 2>&1) &&
        grep -q 'Wrote: .*/boxes-2.3.2-alt1.x86_64.rpm' "$l" &&
        grep -qx '231 tests executed, 231 successful, 0 failed.' "$l"
    }
    check "7.10 пересборка из свежего клона: boxes-2.3.2-alt1, тесты 231/231" t7_rebuild
else
    skip "7.10 пересборка из клона" "не задано HSH_REBUILD=1 или нет клона"
fi

echo
echo "Итого: PASS=$pass FAIL=$fail SKIP=$skip"
[ "$fail" -eq 0 ]
