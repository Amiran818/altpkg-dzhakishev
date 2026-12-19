#!/bin/sh
# Функциональная проверка установленного пакета boxes (ЛР10, задание 7).
# Сравнивает вывод программы с эталонами из каталога expected/ рядом
# со сценарием; от текущего каталога не зависит.
# Использование: boxes-check.sh [путь к программе boxes]
# Код возврата: 0 — все проверки пройдены, 1 — есть расхождения.

B=${1:-boxes}
E=$(cd "$(dirname "$0")" && pwd)/expected
export LANG=C.UTF-8 LC_ALL=C.UTF-8
unset BOXES
fail=0

c_version()  { "$B" -v; }
c_alt()      { printf 'Hello\nПривет, ALT\n' | "$B" -d alt; }
c_stone()    { printf 'boxes\n' | "$B" -d stone; }
c_remove()   { printf 'round trip\n' | "$B" -d alt | "$B" -r; }
c_config()   { "$B" -l | head -n 1; }
c_alt_info() { "$B" -l -d alt | grep -E '^(Author|Configuration File|Tags):'; }

for c in version alt stone remove config alt_info; do
	f=$(echo "$c" | tr _ -).txt
	if "c_$c" 2>&1 | cmp -s - "$E/$f"; then
		echo "PASS $c"
	else
		echo "FAIL $c"
		fail=1
	fi
done
exit $fail
