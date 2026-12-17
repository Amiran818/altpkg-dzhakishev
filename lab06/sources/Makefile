# Makefile - ЛР6: программы поиска и замены на регулярных выражениях POSIX
CC      ?= cc
CFLAGS  ?= -O2 -g
CFLAGS  += -Wall -Wextra
PREFIX  ?= /usr/local
BINDIR  ?= $(PREFIX)/bin
# эталонный набор данных и наборы случаев для цели check
TESTDIR ?= $(firstword $(wildcard tests ../check))
DATA    := $(TESTDIR)/data.txt
SHELL   := /bin/bash

PROGS = dzgrep dzsubst

all: $(PROGS)

dzgrep: dzgrep.o rx.o
dzsubst: dzsubst.o rx.o
dzgrep.o dzsubst.o rx.o: rx.h

# варианты с дефектами - только для демонстрации, не устанавливаются
dzgrep-leak: dzgrep.c rx.c rx.h
	$(CC) $(CFLAGS) -DLEAK -o $@ dzgrep.c rx.c
dzgrep-nocheck: dzgrep.c rx.c rx.h
	$(CC) $(CFLAGS) -DNOCHECK -o $@ dzgrep.c rx.c

# сравнение со штатными утилитами: dzgrep - с grep -E, dzsubst - с sed -E
# (через файлы, а не <(...): в hasher без /proc нет /dev/fd)
check: $(PROGS)
	@n=0; while IFS= read -r re; do \
	    n=$$((n + 1)); \
	    grep -E -- "$$re" $(DATA) > check-grep.out; \
	    ./dzgrep -- "$$re" < $(DATA) > check-dzgrep.out; \
	    diff check-grep.out check-dzgrep.out \
	        || { echo "FAIL grep: $$re"; exit 1; }; \
	done < $(TESTDIR)/grep-cases.txt; echo "dzgrep:  $$n выражений совпадают с grep -E"
	@n=0; while IFS=$$'\t' read -r kind re rep str; do \
	    n=$$((n + 1)); \
	    a=$$(printf '%s\n' "$$str" | sed -E "s/$$re/$$rep/" 2>/dev/null); ra=$$?; \
	    b=$$(./dzsubst -- "$$re" "$$rep" "$$str" 2>/dev/null); rb=$$?; \
	    if [ "$$kind" = ok ]; then \
	        [ $$ra -eq 0 ] && [ $$rb -eq 0 ] && [ "$$a" = "$$b" ] \
	            || { echo "FAIL subst: $$re | $$rep | $$str: '$$a' != '$$b'"; exit 1; }; \
	    else \
	        [ $$ra -ne 0 ] && [ $$rb -ne 0 ] \
	            || { echo "FAIL subst (ожидалась ошибка): $$re | $$rep"; exit 1; }; \
	    fi; \
	done < $(TESTDIR)/subst-cases.txt; echo "dzsubst: $$n случаев совпадают с sed -E"

install: $(PROGS)
	install -d $(DESTDIR)$(BINDIR)
	install -m 755 $(PROGS) $(DESTDIR)$(BINDIR)/

clean:
	rm -f *.o $(PROGS) dzgrep-leak dzgrep-nocheck check-*.out

.PHONY: all check install clean
