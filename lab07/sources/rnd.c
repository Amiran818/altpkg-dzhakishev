/* rnd.c - многократный вызов rand() (ЛР7, задание 4)
 *
 *   rnd LABEL   выводит LABEL и пять псевдослучайных чисел от 0 до 99
 */
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

int main(int argc, char *argv[])
{
    const char *label = argc > 1 ? argv[1] : "rnd";

    srand((unsigned)time(NULL) ^ (unsigned)getpid() << 8);
    printf("%s:", label);
    for (int i = 0; i < 5; i++)
        printf(" %d", rand() % 100);
    putchar('\n');
    return 0;
}
