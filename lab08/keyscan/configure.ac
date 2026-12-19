#                                               -*- Autoconf -*-
# Профиль конфигурации keyscan (ЛР8); заготовка - configure.scan от autoscan

AC_PREREQ([2.71])
AC_INIT([keyscan], [1.0], [dzhakishev@altlinux.org])
AC_CONFIG_SRCDIR([keyscan.c])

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

AC_CONFIG_FILES([Makefile])
AC_OUTPUT
