/* nodelete.c - разделяемый объект предварительной загрузки, запрещающий
 * удаление файлов с заданной подстрокой в имени (ЛР7, задание 6)
 *
 *   NODELETE=keep LD_PRELOAD=./nodelete.so rm keep.txt other.txt
 *
 * Подстрока берётся из переменной NODELETE (по умолчанию "keep").
 * Перехватываются unlink() (mvfile) и unlinkat() (rm из coreutils);
 * для остальных имён вызывается следующее определение - из libc.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>

static int protected(const char *path)
{
    const char *sub = getenv("NODELETE");

    if (sub == NULL || *sub == '\0')
        sub = "keep";
    return strstr(path, sub) != NULL;
}

int unlink(const char *path)
{
    static int (*next)(const char *);

    if (protected(path)) {
        errno = EPERM;
        return -1;
    }
    if (next == NULL)
        next = (int (*)(const char *))dlsym(RTLD_NEXT, "unlink");
    return next(path);
}

int unlinkat(int dirfd, const char *path, int flags)
{
    static int (*next)(int, const char *, int);

    if (protected(path)) {
        errno = EPERM;
        return -1;
    }
    if (next == NULL)
        next = (int (*)(int, const char *, int))dlsym(RTLD_NEXT, "unlinkat");
    return next(dirfd, path, flags);
}
