# Лабораторная работа №8. Адаптация к окружению при сборке

Студент: Джакишев А.М., группа КТ-22-04.
Стенд: ALT Workstation 11.1 (p11), autoconf 2.71, automake 1.16, libtool 2.4.2, gcc 13.2,
pkg-config 0.29.2, librhash 1.3.5, readline 8.2, ncurses 6.5, hasher 1.7.7, gear 2.6.0.

**Gear-репозиторий пакета:** https://github.com/Amiran818/dzhakishev-keyscan (тег `1.0-alt1`)

## Структура каталога

```
lab08/
├── keyscan/   учебный проект: keyscan.c, configure.ac, Makefile.am, tests/notty.sh
├── rhasher/   прикладной проект: rhasher.c, configure.ac, Makefile.am,
│              tests/ (hashes.sh, pipe.sh, данные и эталон), pkgconfig/librhash.pc
├── specs/     dzhakishev-keyscan.spec, gear-rules (.gear/rules)
├── check/     check-lab08.sh, hcfg.sh и hdist.sh (конфигурация в окружении hasher)
└── logs/      журналы конфигурации и сборки, протоколы сеансов (*.typescript)
```

Порождаемые файлы (configure, Makefile.in, config.h.in, aclocal.m4, вспомогательные
сценарии) в репозиторий не входят и перечислены в `.gitignore`.
Проверка: `bash lab08/check/check-lab08.sh` — 34 проверки; проекты копируются во
временный каталог, файлы настройки порождаются заново. Программа с текстовым
интерфейсом проверяется в псевдотерминале `script` с подачей клавиш `a`, F1, `q`.
Группы «пакеты» (`RPMS_DIR`) и «сеть» (`GEAR_URL`) пропускаются при отсутствии ресурса.

## Задание 1. Ограничения make и заготовка профиля

**Что make не решает:** не ищет компилятор и не проверяет, что он работает; не знает,
есть ли библиотека и её заголовочные файлы и как с ней компоновать; не умеет включать
и отключать части проекта по желанию сборщика; не подстраивается под каталоги
установки, кросс-сборку, различия систем; не порождает переносимый заголовочный файл с
результатами проверок. Поэтому Makefile порождается по профилю инструментом, который
сначала исследует машину.

`keyscan` показывает код и наименование клавиши в окне с рамкой; параметры условной
компиляции — `MARGIN` (отступ) и `USE_KEYPAD` (распознавание функциональных клавиш).
Ручная сборка `cc -DUSE_KEYPAD … -lncursesw`: F1 → `KEY_F(1)`; без `USE_KEYPAD` F1
приходит как `ESC O P`, и программа завершается по ESC (`logs/01-*.typescript`).
`./keyscan < /dev/null` → «standard input is not a terminal», код 1.

`autoscan` дал `configure.scan`: `AC_PROG_CC`, `AC_CHECK_HEADERS([unistd.h])`,
`AC_FUNC_ERROR_AT_LINE`, `AC_CONFIG_HEADERS`. Проверки взяты из базы autoscan:
он ищет в исходном тексте известные ему заголовочные файлы и функции, переносимость
которых различается (`unistd.h`; `error` из `error.h` → `AC_FUNC_ERROR_AT_LINE`);
стандартные `stdio.h` и `ncurses.h` в эту базу не входят. Рабочий профиль: `AC_INIT`
с именем, версией и адресом, `AC_CONFIG_SRCDIR([keyscan.c])`. Профиль 11 строк →
`configure` 3815 строк (итоговый 42 → 5892).

## Задание 2. Обязательная и необязательная проверка

| Запись | Отсутствие библиотеки |
|---|---|
| `AC_CHECK_LIB([ncursesw], [initscr], [], [AC_MSG_ERROR([library ncursesw not found: install libncursesw-devel])])` | конфигурация прекращается, код 1 |
| `AC_CHECK_LIB([dzhnosuch], [dzh_nosuch_func])` | `checking … -ldzhnosuch... no`, работа продолжается |

Разница — в четвёртом аргументе (действие при отрицательном результате): обязательная
проверка вызывает `AC_MSG_ERROR`, необязательная его не задаёт. В hasher без
`libncursesw-devel` configure завершился с кодом 1 и заданным сообщением, после
`hsh-install libncursesw-devel` — с кодом 0 (`logs/02-hsh-*.txt`).
**Принцип проверки** (`config.log`): configure пишет временную программу
`char dzh_nosuch_func (void); int main (void) { return dzh_nosuch_func (); }` и
компонует её `gcc -o conftest conftest.c -ldzhnosuch -lncursesw`; успех компоновки —
библиотека есть и содержит функцию. Поэтому нужно имя функции: проверяется не файл, а
то, что компоновщик разрешает символ. Найденная библиотека добавляется в начало `LIBS`
(действие по умолчанию) и через `@LIBS@` попадает в команду компоновки:
`gcc … -o keyscan keyscan.c -lncursesw`.

## Задание 3. config.h и параметры сборки

`autoheader` порождает прототип `config.h.in` — все макросы в виде `#undef`;
`config.status` превращает его в `config.h`, заменяя `#undef` на `#define` с
найденными значениями или комментируя.

| Параметр configure | Макрос config.h | По умолчанию | Другое значение |
|---|---|---|---|
| `--enable-keypad` / `--disable-keypad` | `USE_KEYPAD` | `#define USE_KEYPAD 1` | `/* #undef USE_KEYPAD */` |
| `--enable-margin=N` | `MARGIN` | `#define MARGIN 2` | `#define MARGIN 5` (и 7, 3) |
| `AC_INIT` | `PACKAGE_STRING`, `PACKAGE_BUGREPORT` | `"keyscan 1.0"`, `"dzhakishev@altlinux.org"` | — |
| `AC_CHECK_LIB` | `HAVE_LIBNCURSESW` | `#define HAVE_LIBNCURSESW 1` | — |

Компиляция идёт с `-DHAVE_CONFIG_H -I.` без `-DUSE_KEYPAD`; поведение собранной
программы соответствует параметрам конфигурации (`logs/03-*.typescript`).

## Задание 4. automake и тесты

Последовательность `autoreconf -fisv`: **aclocal** (aclocal.m4 с макросами automake) →
**autoconf** (configure) → **autoheader** (config.h.in) → **automake --add-missing**
(Makefile.in, install-sh, missing, compile, depcomp, test-driver); затем `./configure`
порождает Makefile и config.h, `make` собирает. До объявления `TESTS` цель `check`
ничего не выполняет (код 0, без сводки). После `TESTS = tests/notty.sh` потребовался
`test-driver` (перегенерация по правилу Makefile вызывает automake без
`--add-missing` — нужен повторный `autoreconf -fisv`). Сводка: `# TOTAL: 1`,
`# PASS: 1`, `# FAIL: 0`, протоколы `tests/notty.sh.log`, `.trs`, `test-suite.log`.
Изменённое ожидаемое сообщение → `FAIL`, `make check` код 2; после восстановления — PASS.

## Задание 5. Сборка в отдельном дереве

Исходные для разработчика — `keyscan.c`, `configure.ac`, `Makefile.am`, `tests/`;
для конечного пользователя исходными становятся и порождённые `configure`,
`Makefile.in`, `config.h.in`: он запускает `./configure && make` без autotools.
Порождаются при конфигурации и сборке — `Makefile`, `config.h`, `config.status`,
`config.log`, объектные файлы. Сборка в `../build-keyscan` через путь к `configure`
не изменила перечень файлов каталога исходников (diff пуст); команда компиляции
получила дополнительный `-I<каталог исходников>`: `config.h` лежит в каталоге сборки
(`-I.`), а исходные тексты — в `srcdir`. Удаление каталога сборки — полная очистка;
повторная сборка в новом каталоге — код 0. Цель `gitclean` (`git clean -fdX .`)
удаляет всё, что попадает под `.gitignore`, включая порождённые autotools файлы,
которые `make distclean` оставляет; неотслеживаемые новые исходные файлы не трогает.

## Задание 6. rhasher: обязательная и необязательная зависимость

Команда `АЛГОРИТМ ФАЙЛ` или `АЛГОРИТМ "СТРОКА`; md5, sha1, sha256, sha512, crc32;
строчная первая буква — hex, заглавная — base64. librhash обязательна
(`AC_MSG_ERROR`), readline необязательна (`AC_ARG_WITH([readline])`, по умолчанию
`check`; `--without-readline` отключает при наличии). На терминале строку читает
readline, из канала — `getline` (readline повторял бы ввод в stdout).

| Окружение hasher | configure | Сборка | ldd |
|---|---|---|---|
| без librhash-devel | `rhash.h not found`, код 1 | — | — |
| librhash-devel, без readline-devel | код 0, `readline… no` | `-lrhash`, 2 теста PASS | только librhash |
| оба devel-пакета | код 0 | `-lreadline -lrhash` | libreadline, librhash |
| оба, `--without-readline` | код 0 | `-lrhash` | только librhash |

**pkg-config:** `pkg-config --libs readline` → `-lreadline` (совпадает с `LIBS`);
`--cflags` даёт `-D_DEFAULT_SOURCE -D_XOPEN_SOURCE=600` (из `Requires.private: tinfo`),
которых configure не добавляет. Для librhash в p11 нет `.pc`-файла — составлен
`rhasher/pkgconfig/librhash.pc`; с `PKG_CONFIG_PATH` получаем `-lrhash` (системные
`-L/usr/lib64 -I/usr/include` pkg-config отбрасывает). Тесты: `hashes.sh` — md5/sha1/
sha256 и base64 против `md5sum`, `sha1sum`, `sha256sum`, `base64`; `pipe.sh` — поток
команд из файла, вывод по эталону, 3 сообщения об ошибках в stderr.

## Задание 7. Пакет и макросы-переключатели

Разбор журнала `gear-hsh -v` (`logs/07-gear-hsh.log`):

| Макрос | Развёртка |
|---|---|
| `%autoreconf` | `autoreconf -fisv` |
| `%configure %{subst_enable keypad} --enable-margin=2` | `./configure --build=x86_64-alt-linux --host=… --prefix=/usr --bindir=/usr/bin … --libdir=/usr/lib64 … --disable-dependency-tracking --disable-silent-rules … --enable-keypad --enable-margin=2` |
| `%make_build` | `make -j2` |
| `%makeinstall_std` | `make INSTALL=… install DESTDIR=/usr/src/tmp/dzhakishev-keyscan-buildroot` |
| `%check` + `%make_build check` | `make -j2 check` → `# TOTAL: 1`, `# FAIL: 0` |

В журнале — проверки окружения (`initscr in -lncursesw... yes`, `dzh_nosuch_func…
no`, `ncurses.h... yes`). `%def_enable keypad` задаёт значение по умолчанию,
`%{subst_enable keypad}` подставляет `--enable-keypad`/`--disable-keypad`. Вторая
сборка `gear-hsh --rpmbuild-args="--disable keypad"` без правки spec-файла дала
`--disable-keypad`. Оба пакета установлены в hasher (`rpm -i` через `hsh-run --rooter`):
в первом F1 → `KEY_F(1)`, во втором выход по ESC (`logs/07-keypad-*.typescript`;
`/dev/pts` в hasher не смонтирован, поэтому вместо `script` — `hsh-run --pty`).

## Альтернативные средства сборки

| | autotools | CMake | Meson + Ninja |
|---|---|---|---|
| Профиль | configure.ac (m4 + sh), Makefile.am | CMakeLists.txt (свой язык) | meson.build (декларативный) |
| Нужно пользователю | только sh и make | cmake | meson (python), ninja |
| Порождает | configure → Makefile | Makefile / Ninja / проекты IDE | build.ninja |
| Проверки | `AC_CHECK_LIB`, `AC_CHECK_HEADERS` | `find_package`, `check_include_file` | `dependency()` через pkg-config |
| Параметры | `--enable-*`, `--with-*` | `-DOPTION=ON` | `-Doption=true` |
| Отдельное дерево | возможно (VPATH) | обычно | обязательно |
| Макросы ALT | `%autoreconf`, `%configure` | `%cmake`, `%cmake_build` | `%meson`, `%meson_build` |

## Выводы

1. make описывает порядок сборки, но не исследует машину — это делает configure,
   порождённый autoconf по профилю в 100+ раз короче самого сценария.
2. Обязательную проверку от необязательной отличает только действие при отказе;
   наличие функции проверяется компоновкой временной программы.
3. Параметры сборки передаются в программу через `config.h`, без `-D` вручную.
4. Порядок autotools: aclocal → autoconf → autoheader → automake; тесты — любые
   исполняемые файлы, `make check` выдаёт сводку и ненулевой код при отказе.
5. Сборка в отдельном дереве не трогает исходники; `.gitignore` закрывает все
   порождённые файлы.
6. В spec-файле ALT весь цикл — `%autoreconf`, `%configure`, `%make_build`,
   `%makeinstall_std`, `%check`; переключатель `%def_enable` меняется ключом
   `--disable keypad` без правки spec-файла.
