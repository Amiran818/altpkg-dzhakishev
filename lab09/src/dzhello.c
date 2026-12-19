/*
 * dzhello - демонстрационная программа ЛР9: несколько строк текста
 * и строка со счётчиком в цикле.
 *
 * Вызов: dzhello [N...]
 *   без аргументов счётчик пробегает значения 1, 2, 3;
 *   с аргументами - выводится строка для каждого заданного значения.
 */
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char *argv[])
{
    int i, n;

    fputs("Hello, world!\n", stdout);
    fputs("This program demonstrates message translation.\n", stdout);
    fputs("Counting files in the basket:\n", stdout);

    for (i = 1; i < argc || (argc == 1 && i <= 3); i++) {
        n = argc > 1 ? atoi(argv[i]) : i;
        printf("%d file(s) found\n", n);
    }

    fputs("Done.\n", stdout);
    return 0;
}
