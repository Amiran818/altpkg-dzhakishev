%define boxes_config %_sysconfdir/boxes/boxes-config

Name: boxes
Version: 2.3.2
Release: alt1

Summary: Command line filter to draw and remove ASCII art boxes around text
Summary(ru_RU.UTF-8): Фильтр командной строки, рисующий и снимающий ASCII-рамки вокруг текста
License: GPL-3.0-only
Group: Text tools
Url: https://boxes.thomasjensen.com/

Source: %name-%version.tar
# Сборка: замены эмодзи-свойств для libunistring < 1.0 (в p11 — 0.9.10)
Patch1: boxes-2.3.2-alt-libunistring-emoji.patch
# Сборка: отключаемое удаление символов (debuginfo извлекает rpm-build)
Patch2: boxes-2.3.2-alt-strip-optional.patch
# Размещение: цель install с DESTDIR/PREFIX/BINDIR/MANDIR и GLOBALCONF
Patch3: boxes-2.3.2-alt-install-target.patch
# Функциональное: новый дизайн рамки "alt"
Patch4: boxes-2.3.2-alt-design-alt.patch

BuildRequires: flex bison
BuildRequires: libunistring-devel libpcre2-devel libncurses-devel
# для %%check: шестнадцатеричные эталоны и описание терминала с цветом
BuildRequires: xxd terminfo

%description
boxes is a text filter which can draw various ASCII art boxes around
its input text and remove them again. It is often used to draw comment
boxes around source code and to decorate texts in the terminal.

This package adds the design "alt" to the global configuration.

%description -l ru_RU.UTF-8
boxes — текстовый фильтр, который рисует вокруг входного текста
ASCII-рамки различных дизайнов и умеет снимать их обратно. Часто
используется для оформления комментариев в исходных текстах и
текста в терминале.

В пакет добавлен дизайн рамки "alt".

%prep
%setup
%autopatch -p1

%build
%make_build GLOBALCONF=%boxes_config STRIP_BINARY=false CFLAGS_ADDTL="%optflags"

%install
%makeinstall_std PREFIX=%_prefix GLOBALCONF=%boxes_config

%check
export LANG=C.UTF-8 TERM=xterm-256color
make test

%files
%doc README.md
%_bindir/boxes
%dir %_sysconfdir/boxes
%config(noreplace) %boxes_config
%_man1dir/boxes.1*

%changelog
* Sat Dec 19 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 2.3.2-alt1
- Initial build for ALT Linux.
- Added patches: emoji properties for libunistring < 1.0, optional
  stripping, install target, design "alt".
- Global configuration moved to /etc/boxes/boxes-config.
