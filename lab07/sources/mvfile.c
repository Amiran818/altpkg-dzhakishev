/* mvfile.c - перемещение содержимого файла с проверкой каждого
 * системного вызова (ЛР7, задание 5)
 *
 *   mvfile SOURCE TARGET
 *
 * Содержимое SOURCE переносится в TARGET (прежнее содержимое TARGET
 * замещается), после успешного закрытия TARGET исходный файл удаляется.
 * При любой ошибке переноса TARGET удаляется, SOURCE сохраняется.
 *
 * Коды возврата:
 *   0 - успех
 *   1 - неверные параметры
 *   2 - не открыт исходный файл      (ENOENT, EACCES, ...)
 *   3 - не создан целевой файл       (EACCES, ENOENT, EISDIR, ...)
 *   4 - ошибка чтения                (EIO, ...)
 *   5 - ошибка записи                (ENOSPC, EIO, EFBIG, ...)
 *   6 - ошибка закрытия файла        (EIO, ENOSPC при отложенной записи)
 *   7 - не удалён исходный файл      (EACCES, EPERM, EBUSY) - оба файла сохраняются
 *   8 - неполный перенос: прочитано меньше, чем размер исходного файла
 */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define PROG "mvfile"

static const char *target;
static int target_created;

/* диагностика: системное описание ошибки из strerror(), не свой текст */
static int fail(int code, const char *what, const char *path)
{
    int err = errno;

    fprintf(stderr, "%s: %s %s: %s\n", PROG, what, path, strerror(err));
    if (target_created && unlink(target) != 0)
        fprintf(stderr, "%s: unlink %s: %s\n", PROG, target, strerror(errno));
    return code;
}

int main(int argc, char *argv[])
{
    char buf[4096];
    struct stat st;
    off_t total = 0;
    ssize_t n;
    int in, out;

    if (argc != 3) {
        fprintf(stderr, "usage: %s SOURCE TARGET\n", PROG);
        return 1;
    }
    target = argv[2];

    in = open(argv[1], O_RDONLY);
    if (in < 0)
        return fail(2, "open", argv[1]);
    if (fstat(in, &st) != 0)
        return fail(2, "fstat", argv[1]);

    out = open(target, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out < 0)
        return fail(3, "open", target);
    target_created = 1;

    while ((n = read(in, buf, sizeof(buf))) != 0) {
        if (n < 0) {
            if (errno == EINTR)
                continue;
            return fail(4, "read", argv[1]);
        }
        for (ssize_t done = 0; done < n; ) {
            ssize_t w = write(out, buf + done, n - done);

            if (w < 0) {
                if (errno == EINTR)
                    continue;
                return fail(5, "write", target);
            }
            done += w;
        }
        total += n;
    }

    if (close(in) != 0)
        return fail(6, "close", argv[1]);
    if (close(out) != 0)
        return fail(6, "close", target);

    if (total != st.st_size) {
        errno = EIO;
        fprintf(stderr, "%s: %s: read %lld of %lld bytes\n", PROG, argv[1],
                (long long)total, (long long)st.st_size);
        return fail(8, "incomplete copy of", argv[1]);
    }

    target_created = 0;     /* перенос завершён: целевой файл больше не удаляется */
    if (unlink(argv[1]) != 0)
        return fail(7, "unlink", argv[1]);
    return 0;
}
