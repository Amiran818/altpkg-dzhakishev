# Цепочка получения перевода, описанная вручную (задания 3-5):
#   src/dzhello.c -> po/dzhello.pot -> po/ru.po -> locale/ru/LC_MESSAGES/dzhello.mo
# Исходные файлы: src/dzhello.c, po/ru.po; порождаемые: po/dzhello.pot,
# locale/*/LC_MESSAGES/dzhello.mo, src/dzhello.

DOMAIN    = dzhello
VERSION   = 1.0
LINGUAS   = ru
LOCALEDIR = $(CURDIR)/locale

CC       ?= cc
CFLAGS   ?= -O2 -Wall
CPPFLAGS += -DPACKAGE='"$(DOMAIN)"' -DLOCALEDIR='"$(LOCALEDIR)"'

XGETTEXT_OPTIONS = --keyword=_ --add-comments=TRANSLATORS --from-code=UTF-8 \
	--package-name=$(DOMAIN) --package-version=$(VERSION) \
	--msgid-bugs-address=dzhakishev@altlinux.org

MOFILES = $(LINGUAS:%=$(LOCALEDIR)/%/LC_MESSAGES/$(DOMAIN).mo)

all: src/dzhello $(MOFILES)

src/dzhello: src/dzhello.c
	$(CC) $(CPPFLAGS) $(CFLAGS) -o $@ $<

# шаблон перевода из исходного текста
po/$(DOMAIN).pot: src/dzhello.c
	xgettext $(XGETTEXT_OPTIONS) -o $@ $^

# объединение файла перевода с обновлённым шаблоном
po/%.po: po/$(DOMAIN).pot
	msgmerge --update --previous --backup=none $@ $<
	touch $@

# компиляция перевода в каталог, соответствующий шаблону поиска
$(LOCALEDIR)/%/LC_MESSAGES/$(DOMAIN).mo: po/%.po
	mkdir -p $(@D)
	msgfmt --check --statistics -o $@ $<

clean:
	rm -rf src/dzhello po/$(DOMAIN).pot locale

.PHONY: all clean
.PRECIOUS: po/%.po
