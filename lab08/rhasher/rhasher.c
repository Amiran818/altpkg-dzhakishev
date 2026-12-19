/*
 * rhasher - вычисление хеш-сумм файлов и строк с помощью librhash.
 * ЛР8, Джакишев А.М., КТ-22-04.
 *
 * Команда: АЛГОРИТМ ФАЙЛ  или  АЛГОРИТМ "СТРОКА
 *   алгоритмы: md5, sha1, sha256, sha512, crc32;
 *   первая буква в нижнем регистре - шестнадцатеричный вывод,
 *   в верхнем (MD5, Sha1) - кодирование base64.
 * На терминале строку читает readline (если собран с HAVE_LIBREADLINE),
 * иначе - getline.
 * Ошибки - в stderr, работа продолжается; выход по концу ввода.
 */
#ifdef HAVE_CONFIG_H
#include <config.h>
#endif

#include <ctype.h>
#include <errno.h>
#include <rhash.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>

#ifdef HAVE_LIBREADLINE
#include <readline/history.h>
#include <readline/readline.h>
#endif

static const struct {
    const char *name;
    unsigned id;
} algos[] = {
    { "md5", RHASH_MD5 },
    { "sha1", RHASH_SHA1 },
    { "sha256", RHASH_SHA256 },
    { "sha512", RHASH_SHA512 },
    { "crc32", RHASH_CRC32 },
};

static unsigned find_algo(const char *name)
{
    for (size_t i = 0; i < sizeof(algos) / sizeof(algos[0]); i++)
        if (strcasecmp(name, algos[i].name) == 0)
            return algos[i].id;
    return 0;
}

/* Прочитать команду; NULL - конец ввода. Результат освобождает вызывающий.
 * readline применяется только на терминале: при чтении из файла или канала
 * он повторял бы введённые строки в стандартный вывод. */
static char *read_command(int interactive)
{
    char *line = NULL;
    size_t size = 0;
    ssize_t n;

#ifdef HAVE_LIBREADLINE
    if (interactive) {
        line = readline("rhasher> ");
        if (line && *line)
            add_history(line);
        return line;
    }
#else
    if (interactive) {
        fputs("rhasher> ", stdout);
        fflush(stdout);
    }
#endif
    n = getline(&line, &size, stdin);
    if (n < 0) {
        free(line);
        return NULL;
    }
    if (n > 0 && line[n - 1] == '\n')
        line[n - 1] = '\0';
    return line;
}

static void process(char *line)
{
    unsigned char digest[64];
    char out[130];
    char *algo, *arg, *save;
    unsigned id;
    int res;

    algo = strtok_r(line, " \t", &save);
    if (!algo)
        return;                             /* пустая строка */
    arg = strtok_r(NULL, "", &save);
    while (arg && isspace((unsigned char)*arg))
        arg++;
    if (!(id = find_algo(algo))) {
        fprintf(stderr, "rhasher: unknown algorithm '%s'\n", algo);
        return;
    }
    if (!arg || !*arg) {
        fprintf(stderr, "rhasher: %s: file name or \"string expected\n", algo);
        return;
    }
    if (*arg == '"')
        res = rhash_msg(id, arg + 1, strlen(arg + 1), digest);
    else
        res = rhash_file(id, arg, digest);
    if (res < 0) {
        fprintf(stderr, "rhasher: %s: %s\n", arg, strerror(errno));
        return;
    }
    rhash_print_bytes(out, digest, rhash_get_digest_size(id),
                      isupper((unsigned char)*algo) ? RHPR_BASE64 : RHPR_HEX);
    puts(out);
}

int main(void)
{
    int interactive = isatty(STDIN_FILENO);
    char *line;

    rhash_library_init();
    while ((line = read_command(interactive)) != NULL) {
        process(line);
        free(line);
        fflush(stdout);
    }
    if (interactive)
        putchar('\n');
    return 0;
}
