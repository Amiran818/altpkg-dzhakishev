/*
 * keyscan - показывает код и наименование нажатой клавиши в окне с рамкой.
 * ЛР8, Джакишев А.М., КТ-22-04.
 *
 * Параметры сборки:
 *   MARGIN     - отступ окна от края экрана (по умолчанию 2);
 *   USE_KEYPAD - распознавать последовательности функциональных клавиш
 *                (keypad). Без него клавиша F1 приходит как ESC O P, и
 *                программа завершается по символу ESC.
 * Выход - клавиша q или ESC.
 */
#ifdef HAVE_CONFIG_H
#include <config.h>
#endif

#include <error.h>
#include <ncurses.h>
#include <stdio.h>
#include <unistd.h>

#ifndef MARGIN
#define MARGIN 2
#endif

#ifndef PACKAGE_STRING
#define PACKAGE_STRING "keyscan (manual build)"
#endif
#ifndef PACKAGE_BUGREPORT
#define PACKAGE_BUGREPORT "-"
#endif

#define KEY_ESC 27

int main(void)
{
    WINDOW *win;
    int ch, row = 3;

    if (!isatty(STDIN_FILENO))
        error(1, 0, "standard input is not a terminal");

    initscr();
    cbreak();
    noecho();
    curs_set(0);

    win = newwin(LINES - 2 * MARGIN, COLS - 2 * MARGIN, MARGIN, MARGIN);
#ifdef USE_KEYPAD
    keypad(win, TRUE);
#endif
    box(win, 0, 0);
    mvwprintw(win, 0, 2, " %s ", PACKAGE_STRING);
    mvwprintw(win, 1, 2, "margin %d, keypad %s, bugs: %s", MARGIN,
#ifdef USE_KEYPAD
              "on",
#else
              "off",
#endif
              PACKAGE_BUGREPORT);
    mvwprintw(win, 2, 2, "press keys, q or ESC to quit");
    wrefresh(win);

    while ((ch = wgetch(win)) != 'q' && ch != KEY_ESC && ch != ERR) {
        if (row >= getmaxy(win) - 1) {
            werase(win);
            box(win, 0, 0);
            row = 1;
        }
        mvwprintw(win, row++, 2, "code %4d  name %s", ch, keyname(ch));
        wrefresh(win);
    }

    delwin(win);
    endwin();
    printf("keyscan: exit by %s\n", ch == KEY_ESC ? "ESC" : keyname(ch));
    return 0;
}
