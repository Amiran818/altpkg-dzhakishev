# Makefile - ЛР7: трассировка вызовов и внедрение ошибок
CC      ?= cc
CFLAGS  ?= -O2 -g
CFLAGS  += -Wall -Wextra
PREFIX  ?= /usr/local
BINDIR  ?= $(PREFIX)/bin
# эталоны тестов: tests/ в gear-репозитории, ../check/expected в каталоге работы
TESTDIR ?= $(firstword $(wildcard tests ../check/expected))
STRACE  ?= strace
# протоколы strace - в файлы: вывод программы не смешивается с трассировкой
TRACE   = $(STRACE) -qq -o
export LC_ALL = C

PROGS = mvfile fops
DEMO  = rnd rnd-static fakerand.so nodelete.so

all: $(PROGS)

demo: $(DEMO)

rnd-static: rnd.c
	$(CC) $(CFLAGS) -static -o $@ $<
%.so: %.c
	$(CC) $(CFLAGS) -shared -fPIC -o $@ $< -ldl

# Четыре теста fops; номера вызовов учитывают загрузчик: до main выполняется
# один read (заголовок libc), lseek и unlink загрузчик не вызывает.
check: fops
	@set -e; \
	./fops t-plain.out; \
	diff -u $(TESTDIR)/fops-plain.txt t-plain.out; echo "PASS fops: без внедрения"; \
	$(TRACE) t-readerr.log -e trace=read -e inject=read:error=EIO:when=3 \
	    ./fops t-readerr.out || echo "exit $$?" >> t-readerr.out; \
	diff -u $(TESTDIR)/fops-readerr.txt t-readerr.out; echo "PASS fops: ошибка read"; \
	$(TRACE) t-signals.log -e trace=read,lseek,unlink \
	    -e inject=read:retval=0:when=4 \
	    -e inject=lseek:signal=SIGUSR1:when=2 \
	    -e inject=unlink:signal=SIGUSR2:when=2+ \
	    ./fops t-signals.out 6 || echo "exit $$?" >> t-signals.out; \
	diff -u $(TESTDIR)/fops-signals.txt t-signals.out; echo "PASS fops: retval и сигналы"; \
	$(TRACE) t-nohandler.log -e trace=rt_sigaction,lseek \
	    -e inject=rt_sigaction:error=EINVAL:when=1 \
	    -e inject=lseek:signal=SIGUSR1:when=2 \
	    ./fops t-nohandler.out || true; \
	grep '^+++' t-nohandler.log >> t-nohandler.out; \
	diff -u $(TESTDIR)/fops-nohandler.txt t-nohandler.out; echo "PASS fops: без обработчика сигнала"

# Набор тестов mvfile по таблице «ситуация - код - состояние файлов»
faultcheck: mvfile nodelete.so
	@sh ./mvfile-tests.sh ./mvfile ./nodelete.so > t-mvfile.out 2>&1 || true
	@diff -u $(TESTDIR)/mvfile-tests.txt t-mvfile.out && echo "PASS mvfile: $$(grep -c . t-mvfile.out) ситуаций"

install: $(PROGS)
	install -d $(DESTDIR)$(BINDIR)
	install -m 755 $(PROGS) $(DESTDIR)$(BINDIR)/

clean:
	rm -f $(PROGS) $(DEMO) *.o t-*.out t-*.log fops-*.tmp

.PHONY: all demo check faultcheck install clean
