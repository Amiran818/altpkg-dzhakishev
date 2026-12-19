# Лабораторная работа №9. Интернационализация и локализация

Студент: Джакишев А.М., группа КТ-22-04.
Стенд: ALT Workstation 11.1 (p11), glibc 2.38 (glibc-locales), gettext 0.21, gcc 13.2,
autoconf 2.71, automake 1.16, strace 6.16, hasher 1.7.7, gear 2.6.0.

**Gear-репозиторий пакета:** https://github.com/Amiran818/dzhakishev-i18n (тег `1.0-alt1`)

## Структура каталога

```
lab09/
├── configure.ac, Makefile.am   корневой каталог проекта dzhello (autotools, задание 6)
├── Makefile.manual             цепочка переводов, описанная вручную (задания 3-5)
├── src/        dzhello.c, Makefile.am
├── po/         ru.po (перевод), POTFILES.in, Makevars
├── specs/      dzhakishev-i18n.spec, gear-rules (.gear/rules)
├── check/      check-lab09.sh; data/ - программа задания 1 и состояние до задания 4;
│               expected/ - эталонные выводы
└── logs/       журналы, протоколы трассировки, выводы программы
```

Программа `dzhello [N...]` выводит приветствие, две строки текста, строку со счётчиком
для каждого N (без аргументов — 1, 2, 3) и прощание; с `--enable-total` — итоговую строку.

Проверка: `bash lab09/check/check-lab09.sh` — 33 проверки. Сообщения инструментов
разбираются в `LC_ALL=C`, программа запускается с явным `LC_MESSAGES`, поэтому результат не
зависит от локали стенда. Группы «пакеты» (`RPMS_DIR`), «hasher» (`HSH_DIR`) и «сеть»
(`GEAR_URL`) пропускаются (SKIP) при отсутствии ресурса.

## Задание 1. Локаль и её категории

**Интернационализация (i18n)** — подготовка исходного текста к переводу: вызов
`setlocale`, привязка домена, обёртывание строк в `gettext`, отказ от «склеивания» фраз,
поддержка форм множественного числа. Выполняется разработчиком один раз, на этапе
написания программы. **Локализация (l10n)** — собственно перевод и адаптация к правилам
языка/страны: файлы `*.po` для каждого языка; выполняется переводчиками и сопровождающими
пакетов (в том числе при интеграции в дистрибутив) и продолжается всю жизнь проекта.

| Категория | Назначение |
|---|---|
| `LC_CTYPE` | классы символов, кодировка, преобразование регистра |
| `LC_NUMERIC` | десятичный разделитель и группировка разрядов чисел |
| `LC_TIME` | формат даты и времени, названия дней и месяцев |
| `LC_COLLATE` | порядок сравнения строк (сортировка) |
| `LC_MONETARY` | денежные единицы и их формат |
| **`LC_MESSAGES`** | **язык сообщений программ (выбор перевода gettext), ответы да/нет** |
| `LC_PAPER` | формат бумаги |
| `LC_NAME` | формат обращений к лицам |
| `LC_ADDRESS` | формат почтового адреса |
| `LC_TELEPHONE` | формат телефонного номера |
| `LC_MEASUREMENT` | система мер |
| `LC_IDENTIFICATION` | сведения о самой локали |

Приоритет: `LC_ALL` > `LC_<категория>` > `LANG`. На форматы данных влияют `LC_NUMERIC`,
`LC_TIME`, `LC_MONETARY`, `LC_COLLATE`, `LC_PAPER`, `LC_MEASUREMENT` и др.; на язык
сообщений — только `LC_MESSAGES` (и переменная `LANGUAGE` GNU gettext).

Доступно 501 локаль (`locale -a`), среди них `C.utf8`, `ru_RU.utf8`, `de_DE.utf8`;
локали предоставляет пакет `glibc-locales` (`C.utf8` — `glibc-core`). Немецкая локаль
используется как «локаль без перевода» (`logs/01-locale*.txt`).

Влияние категорий (`logs/01-categories.txt`):
* `LC_COLLATE=C` — `A B C _c a b е ж ё` (по кодам), `ru_RU.UTF-8` — `a A b B _c C е ё ж`
  (без учёта регистра и знаков препинания на первом уровне, ё рядом с е);
* `LC_TIME`: `Sat Dec 19 …` / `Сб 19 дек 2026 …` / `Sa 19 Dez 2026 …`;
* `LC_NUMERIC`: `1234.50` / `1234,50 1 234 567`; в C запятая не разбирается как дробная часть.

Программа без i18n (`check/data/dzhello-plain.c`) при `LC_MESSAGES` = C, ru_RU.UTF-8,
de_DE.UTF-8 выводит одно и то же — `diff` различий не выявляет (`logs/01-out-*.txt`).

## Задание 2. Интернационализация программы

В программу добавлены `setlocale(LC_ALL, "")`, `bindtextdomain(PACKAGE, LOCALEDIR)`,
`textdomain(PACKAGE)`, обёртка `#define _(String) gettext(String)`. Домен `PACKAGE` и
каталог `LOCALEDIR` в тексте не заданы (`#error` при их отсутствии) и передаются ключами
`-DPACKAGE='"dzhello"' -DLOCALEDIR='"/usr/share/locale"'`. Файлов перевода нет — вывод при
трёх языках не изменился (`logs/02-out-*.txt`).

**Домен** — имя каталога сообщений (`dzhello.mo`), в котором ищутся переводы; он отделяет
сообщения одной программы от сообщений других. Несколько доменов одному приложению нужны,
когда оно использует библиотеки со своими переводами (программа — `dzhello`, библиотека —
`libfoo`, функция `dgettext("libfoo", …)`), или когда часть сообщений вынесена в отдельный
каталог (например, сообщения модулей). Один домен на несколько приложений — набор утилит
одного пакета (`coreutils`: `ls`, `cp`, `mv` пользуются доменом `coreutils`).

**Шаблон поиска файла перевода** (strace, `logs/02-strace-usr.txt`), при `LC_MESSAGES=ru_RU.UTF-8`:

```
/usr/share/locale/ru_RU.UTF-8/LC_MESSAGES/dzhello.mo   ENOENT
/usr/share/locale/ru_RU.utf8/LC_MESSAGES/dzhello.mo    ENOENT
/usr/share/locale/ru_RU/LC_MESSAGES/dzhello.mo         ENOENT
/usr/share/locale/ru.UTF-8/LC_MESSAGES/dzhello.mo      ENOENT
/usr/share/locale/ru.utf8/LC_MESSAGES/dzhello.mo       ENOENT
/usr/share/locale/ru/LC_MESSAGES/dzhello.mo            ENOENT
```

Шаблон: `КАТАЛОГ/ЯЗЫК[_ТЕРРИТОРИЯ][.КОДИРОВКА]/LC_MESSAGES/ДОМЕН.mo`, где КАТАЛОГ задаёт
`bindtextdomain`, ДОМЕН — `textdomain` (или аргумент `dgettext`), ЯЗЫК — значение категории
`LC_MESSAGES` (от полного имени к сокращённому), `LC_MESSAGES` — имя категории. Все обращения
завершились ENOENT, поэтому выводятся исходные строки. При `-DLOCALEDIR="…/lab09/locale"` пути
сменились на `…/lab09/locale/ru_RU.UTF-8/…` (`logs/02-strace-local.txt`).

## Задание 3. Создание перевода

`xgettext --keyword=_ --add-comments=TRANSLATORS …` → `po/dzhello.pot`: служебный заголовок
(Project-Id-Version, Report-Msgid-Bugs-To, POT-Creation-Date, Content-Type с `CHARSET`,
пометка `#, fuzzy`), для каждой записи — комментарий разработчика `#.`, ссылка `#: файл:строка`,
флаг `#, c-format` для строк с `%d`, `msgid` и пустой `msgstr`. **Идентификатор сообщения —
сам исходный текст строки** (`msgid`). Обёрток в тексте 5, записей в шаблоне 5; строки
`#error` и необёрнутые строки в шаблон не попали.

`msginit --locale=ru_RU.UTF-8` создал `po/ru.po`; по сравнению с шаблоном появились
`Language: ru`, `charset=UTF-8`, `Plural-Forms: nplurals=3; plural=…`, даты, снята пометка
`fuzzy` заголовка (`logs/03-pot-vs-po.diff`). После заполнения: `msgfmt --check --statistics`
— «5 переведённых сообщений», ошибок нет; `.mo` помещён в `locale/ru/LC_MESSAGES/dzhello.mo`.
При `LC_MESSAGES=ru_RU.UTF-8` выводятся русские строки, при `C.UTF-8` — исходные
(`logs/03-out-*.txt`).

Замечание: `LC_CTYPE` должна быть UTF-8 (`LANG=C.UTF-8`), иначе gettext перекодирует перевод в
ASCII и кириллица заменится на `?`.

## Задание 4. Обновление перевода

Изменена строка `This program demonstrates message translation.` → `…the translation of
messages.`, добавлена `Have a nice day!`, удалена `Done.`. После `xgettext` и
`msgmerge --update --previous` (`logs/04-merge-states.txt`, `logs/04-ru-merged.po`):

| Случай | Состояние в ru.po | Назначение |
|---|---|---|
| изменённая строка | `#, fuzzy`, `#\| msgid` — старый текст, перевод старый | подсказка переводчику: перевод близок, но требует проверки |
| новая строка | `msgstr ""` | нужно перевести |
| исчезнувшая строка | `#~ msgid "Done.\n"` / `#~ msgstr "Готово.\n"` | перевод не теряется: строка может вернуться, перевод — использоваться повторно |

`msgfmt` не включает неточные переводы в `.mo`: строка выводилась по-английски
(`logs/04-out-fuzzy.txt`). После снятия `#, fuzzy` и перекомпиляции — по-русски
(`logs/04-out-fixed.txt`).

Цепочка в `Makefile.manual`: `src/dzhello.c → po/dzhello.pot (xgettext) → po/ru.po
(msgmerge -U) → locale/ru/LC_MESSAGES/dzhello.mo (msgfmt)`. После `touch src/dzhello.c`
make выполнил `cc`, `xgettext`, `msgmerge`, `msgfmt` (`logs/04-make-chain.txt`).

**Исходные файлы:** `src/dzhello.c` (пишет разработчик), `po/ru.po` (пишет переводчик —
переводы нельзя получить автоматически). **Порождаемые:** `po/dzhello.pot` (всегда
получается из исходного текста), `*.mo`/`*.gmo` (компиляция `.po`), программа. Они
исключены в `.gitignore`; в репозитории `git status` показывает только исходные файлы.

## Задание 5. Формы множественного числа

Строка счётчика выводится через `ngettext("%d file found\n", "%d files found\n", n)`.
В шаблоне появилась запись с `msgid_plural`, в `ru.po` — `msgstr[0..2]`
(`logs/05-plural-merged.txt`; старый перевод перенесён с пометкой fuzzy).

```
Plural-Forms: nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 :
              n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);
```

* форма 0 — `n` оканчивается на 1, кроме 11: 1, 21, 101 → «найден 1 файл»;
* форма 1 — оканчивается на 2–4, кроме 12–14: 2, 4, 22 → «найдено 2 файла»;
* форма 2 — остальные: 0, 5, 11–14, 25, 111, 1000 → «найдено 5 файлов».

Неочевидные значения — 11–14 и 111 (форма 2, хотя оканчиваются на 1–4). В английском
`nplurals=2; plural=(n != 1)` — две формы (`1 file`, `N files`), поэтому при `C` используются
2 формы, при русском — 3 (`logs/05-out-c.txt`, `logs/05-out-ru.txt`). `msgfmt --check`
отвергает перевод, где у записи 2 формы при `nplurals=3` (`logs/05-check-bad.txt`).

## Задание 6. Раздельное хранение и штатная поддержка переводов

* `Makefile.am`: `SUBDIRS = po src`; `src/Makefile.am`: `bin_PROGRAMS = dzhello`,
  `AM_CPPFLAGS = -DLOCALEDIR=\"$(localedir)\"`, `LDADD = $(LIBINTL)`;
* `configure.ac`: `AM_GNU_GETTEXT([external])`, `AM_GNU_GETTEXT_REQUIRE_VERSION([0.21])`,
  `ALL_LINGUAS="ru"`, `AC_CONFIG_FILES([… po/Makefile.in])`, параметр
  `AC_ARG_ENABLE([total])` + `AS_IF` + `AC_DEFINE([WITH_TOTAL])`;
* `po/POTFILES.in` — `src/dzhello.c`; `po/Makevars` — из `Makevars.template`
  (изменены `XGETTEXT_OPTIONS`, `COPYRIGHT_HOLDER`, `MSGID_BUGS_ADDRESS`).

`autoreconf -fisv` запустил `autopoint` (скопировал `po/Makefile.in.in`, `m4/gettext.m4` и
др.), `aclocal`, `autoconf`, `autoheader`, `automake`. `make` сам обновил шаблон и перевод и
скомпилировал `po/ru.gmo` (`msgmerge --update`, `msgfmt -c --statistics`,
`logs/06-make.txt`). Домен — `#define PACKAGE "dzhello"` в `config.h`; каталог —
`-DLOCALEDIR=\"…/share/locale\"` в команде gcc. Конфигурация с `--enable-total` и без него
различается строкой `#define WITH_TOTAL 1` / `/* #undef WITH_TOTAL */`
(`logs/06-config.diff`). Перечень языков `ALL_LINGUAS="ru"` совпадает с `po/*.po`.
После правки `ru.po` `.gmo` пересобирается целью `make -C po update-gmo`.

## Задание 7. Пакет с переводами

Переводы устанавливаются в `%_datadir/locale` (`/usr/share/locale`) по шаблону
`каталог локалей/код языка/LC_MESSAGES/домен.mo`. В `%files` — шаблон
`%_datadir/locale/*/LC_MESSAGES/dzhello.mo`: новый язык (новый `po/xx.po` и `ALL_LINGUAS`)
не требует правки spec-файла. Переключатель: `%def_enable total` и
`%configure %{subst_enable total}`.

`gear-hsh` (`logs/07-gear-hsh.log`): `autoreconf` → `autopoint`; `./configure … --enable-total`;
обновление `msgmerge --update … ru.po dzhello.pot`; компиляция `msgfmt -c --statistics -o ru.gmo`
(6 переведённых); установка `installing ru.gmo as …/buildroot/usr/share/locale/ru/LC_MESSAGES/dzhello.mo`.
Второй вариант — `gear-hsh --rpmbuild-args="--disable total"` без правки spec
(`./configure … --disable-total`, `logs/07-gear-hsh-nototal.log`).

В окружении hasher (+ `glibc-locales`) пакет установлен `rpm -i`: при `ru_RU.UTF-8` —
перевод и «Всего: 8 файлов», при `C.UTF-8` и `de_DE.UTF-8` (перевода нет) — исходные строки;
в варианте `--disable-total` итоговой строки нет (`logs/07-run-on.txt`, `07-run-off.txt`).
`rpm -qf /usr/share/locale/ru/LC_MESSAGES/dzhello.mo` → `dzhakishev-i18n-1.0-alt1.x86_64`
(`logs/07-hsh-files.txt`).

## Задание 8. Проверка и публикация

`check/check-lab09.sh`: 1.1–7.8, PASS/FAIL/SKIP по каждой, итог и код возврата ≠ 0 при
FAIL. Приёмка: свежие клоны обоих репозиториев → 33 PASS, код 0, при другой локали стенда
(`LANG=de_DE.UTF-8 LC_ALL=ru_RU.UTF-8`) — тот же результат. Если вернуть `#, fuzzy` одному
переводу в `po/ru.po` («Hello, world!»), проверки 3.3 (статистика msgfmt), 3.4 и 6.5 (вывод
по эталону) выводят FAIL: 30 PASS, 3 FAIL, код 1; после снятия пометки — снова 33 PASS, код 0.

## Выводы

Механизм gettext состоит из трёх частей: программа выбирает локаль и домен, строки
обёрнуты функцией перевода, а библиотека ищет `.mo` по шаблону
`каталог/язык/LC_MESSAGES/домен.mo`. Исходными являются только текст программы и `.po`,
шаблон и `.mo` порождаются. `msgmerge` сохраняет работу переводчика: изменённые строки
помечаются fuzzy и не применяются до проверки, исчезнувшие комментируются. Формы
множественного числа задаются формулой в заголовке перевода, а не в программе, поэтому
код с `ngettext` одинаков для любого языка. `AM_GNU_GETTEXT` и `po/Makefile` из gettext
полностью заменяют ручные правила, а шаблон в `%files` делает spec-файл независимым от
набора языков.
