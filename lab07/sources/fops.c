/* fops.c - последовательность однотипных операций с файлами с записью
 * хода работы в файл вывода и обработкой сигналов (ЛР7, задание 7)
 *
 *   fops OUTPUT [N]
 *
 * N раз (по умолчанию 5): создать fops-I.tmp, записать строку, прочитать
 * её обратно, закрыть и удалить файл. Ход работы пишется в OUTPUT.
 *   SIGUSR1 - информационный: в OUTPUT записывается номер текущей операции;
 *   SIGUSR2 - на третьем получении программа завершается с кодом 3.
 * Коды возврата: 0 - успех, 1 - параметры, 2 - не открыт OUTPUT,
 *   4 - ошибка операции с файлом, 3 - завершение по SIGUSR2.
 * Если обработчик не установлен (ошибка sigaction), программа продолжает
 * работу, и сигнал выполняет действие по умолчанию - завершение процесса.
 */
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int outfd = -1;
static volatile sig_atomic_t step;
static volatile sig_atomic_t usr2_count;

static void on_usr1(int sig)
{
    (void)sig;
    dprintf(outfd, "SIGUSR1: operation %d in progress\n", (int)step);
}

static void on_usr2(int sig)
{
    (void)sig;
    usr2_count++;
    dprintf(outfd, "SIGUSR2: %d of 3\n", (int)usr2_count);
    if (usr2_count >= 3) {
        dprintf(outfd, "stop by SIGUSR2\n");
        _exit(3);
    }
}

static void set_handler(int sig, void (*fn)(int), const char *name)
{
    struct sigaction sa;

    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = fn;
    sigemptyset(&sa.sa_mask);
    sa.sa_flags = SA_RESTART;
    if (sigaction(sig, &sa, NULL) != 0)
        dprintf(outfd, "sigaction %s: %s\n", name, strerror(errno));
}

static int op_fail(int i, const char *what, int fd, const char *path)
{
    dprintf(outfd, "%d: %s: %s\n", i, what, strerror(errno));
    if (fd >= 0)
        close(fd);
    unlink(path);
    return 4;
}

int main(int argc, char *argv[])
{
    int n = argc > 2 ? atoi(argv[2]) : 5;

    if (argc < 2 || argc > 3 || n <= 0) {
        fprintf(stderr, "usage: fops OUTPUT [N]\n");
        return 1;
    }
    outfd = open(argv[1], O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (outfd < 0) {
        fprintf(stderr, "fops: %s: %s\n", argv[1], strerror(errno));
        return 2;
    }
    set_handler(SIGUSR1, on_usr1, "SIGUSR1");
    set_handler(SIGUSR2, on_usr2, "SIGUSR2");

    for (int i = 1; i <= n; i++) {
        char path[32], text[32], back[32];
        int len, fd;
        ssize_t r;

        step = i;
        snprintf(path, sizeof(path), "fops-%d.tmp", i);
        len = snprintf(text, sizeof(text), "record %d\n", i);

        fd = open(path, O_RDWR | O_CREAT | O_TRUNC, 0600);
        if (fd < 0)
            return op_fail(i, "create", -1, path);
        if (write(fd, text, len) != len)
            return op_fail(i, "write", fd, path);
        if (lseek(fd, 0, SEEK_SET) != 0)
            return op_fail(i, "lseek", fd, path);
        r = read(fd, back, sizeof(back));
        if (r < 0)
            return op_fail(i, "read", fd, path);
        if (r != len || memcmp(text, back, len) != 0)
            dprintf(outfd, "%d: short read: %zd of %d bytes\n", i, r, len);
        else
            dprintf(outfd, "%d: %s written and read back\n", i, path);
        if (close(fd) != 0)
            return op_fail(i, "close", -1, path);
        if (unlink(path) != 0)
            return op_fail(i, "unlink", -1, path);
    }
    dprintf(outfd, "done: %d operations\n", n);
    return close(outfd) == 0 ? 0 : 4;
}
