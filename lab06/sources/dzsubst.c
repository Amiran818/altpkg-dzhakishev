/* dzsubst.c - однократная замена по регулярному выражению (ЛР6, задание 6)
 *
 *   dzsubst [-c] REGEX REPLACEMENT STRING
 *   dzsubst -x REPLACEMENT        вывести текст подстановки как получен
 *
 * Аналог `printf '%s\n' STRING | sed -E 's/REGEX/REPLACEMENT/'`.
 * В подстановке: \1..\9 - содержимое кармана, & и \0 - всё совпадение,
 * \\ - обратная косая черта, \& - символ &.
 * -c - режим выделения: подстановка из каждого кармана своим цветом.
 * Код возврата: 0 - успех, 1 - ошибка в подстановке, 2 - ошибка выражения
 * или параметров.
 */
#include <locale.h>
#include <regex.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "rx.h"

#define PROG "dzsubst"

static int color;

static void usage(void)
{
    fprintf(stderr, "usage: %s [-c] REGEX REPLACEMENT STRING\n"
                    "       %s -x REPLACEMENT\n", PROG, PROG);
}

/* проверка подстановки до сопоставления: ссылки на несуществующие
 * карманы и одиночная обратная косая черта в конце - ошибки */
static int check_repl(const char *rep, size_t nsub)
{
    for (const char *p = rep; *p; p++) {
        if (*p != '\\')
            continue;
        p++;
        if (*p == '\0') {
            fprintf(stderr, "%s: trailing backslash in replacement\n", PROG);
            return 1;
        }
        if (*p >= '0' && *p <= '9' && (size_t)(*p - '0') > nsub) {
            fprintf(stderr, "%s: invalid reference \\%c: expression has %zu group(s)\n",
                    PROG, *p, nsub);
            return 1;
        }
    }
    return 0;
}

static void put_group(const char *s, const regmatch_t *m, int k)
{
    if (m[k].rm_so == -1)
        return;                     /* карман не участвовал в совпадении */
    if (color)
        printf("\033[1;%dm", 31 + k % 6);
    fwrite(s + m[k].rm_so, 1, m[k].rm_eo - m[k].rm_so, stdout);
    if (color)
        fputs("\033[0m", stdout);
}

int main(int argc, char *argv[])
{
    regex_t re;
    regmatch_t m[10];
    const char *rep, *s;
    int opt;

    setlocale(LC_ALL, "");
    while ((opt = getopt(argc, argv, "cx")) != -1) {
        switch (opt) {
        case 'c':
            color = 1;
            break;
        case 'x':
            if (optind != argc - 1) {
                usage();
                return 2;
            }
            fputs(argv[optind], stdout);
            return 0;
        default:
            usage();
            return 2;
        }
    }
    if (argc - optind != 3) {
        usage();
        return 2;
    }
    rep = argv[optind + 1];
    s = argv[optind + 2];

    if (rx_compile(&re, argv[optind], REG_EXTENDED, PROG) != 0)
        return 2;
    if (re.re_nsub > 9 || check_repl(rep, re.re_nsub) != 0) {
        regfree(&re);
        return 1;
    }

    if (regexec(&re, s, 10, m, 0) != 0) {
        puts(s);                    /* совпадения нет - строка без изменений */
        regfree(&re);
        return 0;
    }

    fwrite(s, 1, m[0].rm_so, stdout);
    for (const char *p = rep; *p; p++) {
        if (*p == '&') {
            put_group(s, m, 0);
        } else if (*p == '\\') {
            p++;
            if (*p >= '0' && *p <= '9')
                put_group(s, m, *p - '0');
            else
                putchar(*p);        /* \\ -> \, \& -> & */
        } else {
            putchar(*p);
        }
    }
    puts(s + m[0].rm_eo);
    regfree(&re);
    return 0;
}
