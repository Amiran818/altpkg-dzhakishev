/* rx.c - общие функции работы с регулярными выражениями POSIX (ЛР6) */
#include <stdio.h>
#include <stdlib.h>
#include "rx.h"

int rx_compile(regex_t *re, const char *pattern, int cflags, const char *prog)
{
    int rc = regcomp(re, pattern, cflags);

    if (rc != 0) {
        /* первый вызов узнаёт длину сообщения, второй его заполняет */
        size_t len = regerror(rc, re, NULL, 0);
        char *msg = malloc(len);

        if (msg != NULL) {
            regerror(rc, re, msg, len);
            fprintf(stderr, "%s: '%s': %s\n", prog, pattern, msg);
            free(msg);
        }
    }
    return rc;
}
