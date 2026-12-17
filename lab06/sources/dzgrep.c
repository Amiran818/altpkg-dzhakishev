/* dzgrep.c - ограниченный аналог grep -E (ЛР6, задание 5)
 *
 *   dzgrep REGEX        выводит строки стандартного ввода, соответствующие REGEX
 *   dzgrep -g REGEX     второй вариант: для каждой совпавшей строки выводит
 *                       содержимое карманов с начальной и конечной позицией
 *
 * Код возврата как у grep: 0 - есть совпадения, 1 - нет, 2 - ошибка.
 * Варианты сборки для демонстрации дефектов:
 *   -DLEAK     буфер getline() не освобождается и не переиспользуется;
 *   -DNOCHECK  результат regcomp() не проверяется.
 */
#include <locale.h>
#include <regex.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "rx.h"

#define PROG "dzgrep"

static void usage(void)
{
    fprintf(stderr, "usage: %s [-g] REGEX < FILE\n", PROG);
}

static void print_groups(const char *line, const regex_t *re, const regmatch_t *m)
{
    for (size_t i = 1; i <= re->re_nsub; i++) {
        if (m[i].rm_so == -1) {
            printf("  \\%zu -\n", i);
            continue;
        }
        printf("  \\%zu %d-%d '%.*s'\n", i, (int)m[i].rm_so, (int)m[i].rm_eo,
               (int)(m[i].rm_eo - m[i].rm_so), line + m[i].rm_so);
    }
}

int main(int argc, char *argv[])
{
    int groups = 0, opt, found = 0;
    regex_t re;
    regmatch_t *m;
    char *line = NULL;
    size_t cap = 0;
    ssize_t len;
    unsigned long no = 0;

    setlocale(LC_ALL, "");
    while ((opt = getopt(argc, argv, "g")) != -1) {
        if (opt != 'g') {
            usage();
            return 2;
        }
        groups = 1;
    }
    if (optind != argc - 1) {
        usage();
        return 2;
    }

#ifdef NOCHECK
    regcomp(&re, argv[optind], REG_EXTENDED);   /* дефект: результат не проверен */
#else
    if (rx_compile(&re, argv[optind], REG_EXTENDED, PROG) != 0)
        return 2;
#endif

    m = calloc(re.re_nsub + 1, sizeof(*m));
    if (m == NULL) {
        perror(PROG);
        regfree(&re);
        return 2;
    }

    while ((len = getline(&line, &cap, stdin)) != -1) {
        no++;
        if (len > 0 && line[len - 1] == '\n')
            line[len - 1] = '\0';
        if (regexec(&re, line, re.re_nsub + 1, m, 0) == 0) {
            found = 1;
            if (groups) {
                printf("%lu: %s\n", no, line);
                print_groups(line, &re, m);
            } else {
                puts(line);
            }
        }
#ifdef LEAK
        line = NULL;    /* дефект: прежний буфер теряется без free() */
        cap = 0;
#endif
    }

    free(line);
    free(m);
    regfree(&re);
    return found ? 0 : 1;
}
