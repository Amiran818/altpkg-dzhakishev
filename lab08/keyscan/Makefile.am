# Makefile.am - прототип файла описания сборки (automake)
bin_PROGRAMS = keyscan
keyscan_SOURCES = keyscan.c
keyscan_CFLAGS = -Wall -Wextra

# тесты: любой исполняемый файл, ненулевой код - тест не пройден
TESTS = tests/notty.sh
EXTRA_DIST = $(TESTS)
