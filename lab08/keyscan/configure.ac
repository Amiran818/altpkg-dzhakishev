#                                               -*- Autoconf -*-
# Профиль конфигурации keyscan (ЛР8); заготовка - configure.scan от autoscan

AC_PREREQ([2.71])
AC_INIT([keyscan], [1.0], [dzhakishev@altlinux.org])
AC_CONFIG_SRCDIR([keyscan.c])
AC_CONFIG_HEADERS([config.h])
AM_INIT_AUTOMAKE([foreign -Wall])

# Checks for programs.
AC_PROG_CC

# Checks for libraries.
# обязательная: при отсутствии конфигурация прекращается
AC_CHECK_LIB([ncursesw], [initscr], [],
             [AC_MSG_ERROR([library ncursesw not found: install libncursesw-devel])])
# необязательная (заведомо отсутствующая): только отрицательный результат
AC_CHECK_LIB([dzhnosuch], [dzh_nosuch_func])

# Checks for header files.
AC_CHECK_HEADERS([unistd.h error.h])
AC_CHECK_HEADER([ncurses.h], [],
                [AC_MSG_ERROR([ncurses.h not found: install libncursesw-devel])])

# Параметры сборки
# переключатель без значения: распознавание функциональных клавиш (keypad)
AC_ARG_ENABLE([keypad],
              [AS_HELP_STRING([--disable-keypad],
                              [do not decode function key sequences (exit on ESC)])],
              [], [enable_keypad=yes])
AS_IF([test "x$enable_keypad" != xno],
      [AC_DEFINE([USE_KEYPAD], [1], [Decode function key sequences with keypad()])])

# параметр со значением: отступ окна от края экрана
AC_ARG_ENABLE([margin],
              [AS_HELP_STRING([--enable-margin=N], [window margin from screen edge @<:@2@:>@])],
              [margin=$enableval], [margin=2])
AS_CASE([$margin], [''|*[[!0-9]]*], [AC_MSG_ERROR([--enable-margin requires a number, got '$margin'])])
AC_DEFINE_UNQUOTED([MARGIN], [$margin], [Window margin from screen edge])

AC_CONFIG_FILES([Makefile])
AC_OUTPUT
