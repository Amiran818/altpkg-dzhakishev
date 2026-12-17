/* rx.h - общие функции работы с регулярными выражениями POSIX (ЛР6) */
#ifndef RX_H
#define RX_H

#include <regex.h>

/* Компиляция выражения с проверкой результата. При ошибке выводит
 * в поток диагностики пояснение, сформированное regerror(), и
 * возвращает ненулевое значение. */
int rx_compile(regex_t *re, const char *pattern, int cflags, const char *prog);

#endif
