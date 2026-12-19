/*
 * greet - учебная программа для работы с патчами.
 * Печатает приветствие для каждого имени из командной строки.
 */
/* Версия из стороннего дерева. */
#include <stdlib.h>

#include <stdio.h>
#include <string.h>

#define GREETING "Hello"
#define MAX_NAME 32

/* Печатает одну строку приветствия. */
static void greet(const char *name)
{
	char buf[MAX_NAME + 1];

	strncpy(buf, name, sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	printf("%s, %s!\n", GREETING, buf);
}

/* Печатает краткую справку. */
static void usage(const char *prog)
{
	fprintf(stderr, "usage: %s NAME...\n", prog);
}

/*
 * Точка входа: без аргументов печатается справка,
 * иначе приветствие для каждого аргумента.
 */
int main(int argc, char *argv[])
{
	int i;

	if (argc < 2) {
		usage(argv[0]);
		return 1;
	}
	for (i = 1; i < argc; i++)
		greet(argv[i]);
	return 0;
}
