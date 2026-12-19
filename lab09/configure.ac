#                                               -*- Autoconf -*-
# Профиль проекта dzhello: штатная поддержка переводов (gettext)
AC_PREREQ([2.71])
AC_INIT([dzhello], [1.0], [dzhakishev@altlinux.org])
AC_CONFIG_SRCDIR([src/dzhello.c])
AC_CONFIG_HEADERS([config.h])
AC_CONFIG_AUX_DIR([build-aux])
AC_CONFIG_MACRO_DIR([m4])
AM_INIT_AUTOMAKE([foreign -Wall])

AC_PROG_CC

# Внешняя система переводов (gettext из состава ОС), не ниже 0.21
AM_GNU_GETTEXT([external])
AM_GNU_GETTEXT_REQUIRE_VERSION([0.21])
# Перечень языков, для которых есть файлы po/*.po
ALL_LINGUAS="ru"

# Дополнительная функциональность: итоговая строка с общим числом файлов
AC_ARG_ENABLE([total],
    [AS_HELP_STRING([--enable-total], [print the total number of files])],
    [], [enable_total=no])
AS_IF([test "x$enable_total" = xyes],
    [AC_DEFINE([WITH_TOTAL], [1], [Define to print the total number of files.])])

AC_CONFIG_FILES([Makefile src/Makefile po/Makefile.in])
AC_OUTPUT
