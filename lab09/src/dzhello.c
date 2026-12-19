/*
 * dzhello - демонстрационная программа ЛР9: несколько строк текста
 * и строка со счётчиком в цикле.
 *
 * Вызов: dzhello [N...]
 *   без аргументов счётчик пробегает значения 1, 2, 3;
 *   с аргументами - выводится строка для каждого заданного значения.
 *
 * Домен переводов (PACKAGE) и каталог поиска переводов (LOCALEDIR)
 * в исходном тексте не задаются - их определяют при компиляции:
 *   cc -DPACKAGE='"dzhello"' -DLOCALEDIR='"/usr/share/locale"' ...
 */
#include <stdio.h>
#include <stdlib.h>
#include <locale.h>
#include <libintl.h>

#define _(String) gettext(String)

#ifndef PACKAGE
# error "не задан домен переводов: -DPACKAGE=..."
#endif
#ifndef LOCALEDIR
# error "не задан каталог переводов: -DLOCALEDIR=..."
#endif

int main(int argc, char *argv[])
{
    int i, n;

    setlocale(LC_ALL, "");
    bindtextdomain(PACKAGE, LOCALEDIR);
    textdomain(PACKAGE);

    /* TRANSLATORS: the traditional first line of output */
    fputs(_("Hello, world!\n"), stdout);
    fputs(_("This program demonstrates the translation of messages.\n"), stdout);
    /* TRANSLATORS: header of the list printed by the counter loop */
    fputs(_("Counting files in the basket:\n"), stdout);

    for (i = 1; i < argc || (argc == 1 && i <= 3); i++) {
        n = argc > 1 ? atoi(argv[i]) : i;
        /* TRANSLATORS: %d is the number of files */
        printf(ngettext("%d file found\n", "%d files found\n", n), n);
    }

    /* TRANSLATORS: farewell printed at the end */
    fputs(_("Have a nice day!\n"), stdout);
    return 0;
}
