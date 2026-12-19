#                                               -*- Autoconf -*-
# Профиль конфигурации rhasher (ЛР8, задание 6)

AC_PREREQ([2.71])
AC_INIT([rhasher], [1.0], [dzhakishev@altlinux.org])
AC_CONFIG_SRCDIR([rhasher.c])
AC_CONFIG_HEADERS([config.h])
AM_INIT_AUTOMAKE([foreign])

AC_PROG_CC

# Обязательная зависимость: без librhash конфигурация прекращается
AC_CHECK_HEADER([rhash.h], [], [AC_MSG_ERROR([rhash.h not found: install librhash-devel])])
AC_CHECK_LIB([rhash], [rhash_msg], [],
             [AC_MSG_ERROR([library rhash not found: install librhash-devel])])

# Необязательная зависимость: readline, отключается --without-readline
AC_ARG_WITH([readline],
            [AS_HELP_STRING([--without-readline], [read commands with getline instead of readline])],
            [], [with_readline=check])
AS_IF([test "x$with_readline" != xno],
      [AC_CHECK_LIB([readline], [readline], [],
                    [AS_IF([test "x$with_readline" = xyes],
                           [AC_MSG_ERROR([--with-readline given, but readline not found])])])])

AC_CHECK_HEADERS([strings.h unistd.h])

AC_CONFIG_FILES([Makefile])
AC_OUTPUT
