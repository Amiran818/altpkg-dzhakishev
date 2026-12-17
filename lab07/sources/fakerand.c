/* fakerand.c - подмена rand() предварительной загрузкой (ЛР7, задание 4)
 *
 *   cc -shared -fPIC -o fakerand.so fakerand.c
 *   LD_PRELOAD=./fakerand.so ./rnd test
 */
int rand(void)
{
    return 42;      /* «случайное» число всегда одно и то же */
}
