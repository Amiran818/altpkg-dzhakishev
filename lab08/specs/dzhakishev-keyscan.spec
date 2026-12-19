%def_enable keypad

Name: dzhakishev-keyscan
Version: 1.0
Release: alt1

Summary: Show code and name of pressed keys in a framed ncurses window (lab 8)
License: GPL-2.0-or-later
Group: Terminals
Url: https://github.com/Amiran818/dzhakishev-keyscan

Source: %name-%version.tar

BuildRequires: libncursesw-devel

%description
keyscan shows the code and the curses name of every pressed key in a
framed window. Build options: decoding of function key sequences
(--enable-keypad, controlled by the "keypad" switch of this package)
and the window margin (--enable-margin=N).
Laboratory work 8, Dzhakishev A.M., group KT-22-04.

%prep
%setup

%build
%autoreconf
%configure %{subst_enable keypad} --enable-margin=2
%make_build

%install
%makeinstall_std

%check
%make_build check

%files
%_bindir/keyscan

%changelog
* Sat Dec 19 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 1.0-alt1
- Initial build
