# Makefile.am - прототип файла описания сборки (automake)
bin_PROGRAMS = keyscan
keyscan_SOURCES = keyscan.c
keyscan_CFLAGS = -Wall -Wextra

# тесты: любой исполняемый файл, ненулевой код - тест не пройден
TESTS = tests/notty.sh
EXTRA_DIST = $(TESTS)

# очистка рабочего дерева средствами git: удаляются только файлы,
# попадающие под исключения .gitignore (порождённые), новые исходные
# тексты и отслеживаемые файлы не затрагиваются
gitclean:
	git -C $(srcdir) clean -fdX .

.PHONY: gitclean
