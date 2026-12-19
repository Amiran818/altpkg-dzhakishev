CC ?= cc
CFLAGS ?= -O2 -Wall -Wextra
PREFIX ?= /usr/local

all: greet

greet: greet.c
	$(CC) $(CFLAGS) -o $@ greet.c

install: greet
	install -D -m 755 greet $(DESTDIR)$(PREFIX)/bin/greet

clean:
	rm -f greet
