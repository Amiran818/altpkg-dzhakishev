Name: dzhakishev-regex
Version: 1.0
Release: alt1

Summary: Search and substitution utilities based on POSIX regular expressions (lab 6)
License: GPL-2.0-or-later
Group: Text tools
Url: https://github.com/Amiran818/dzhakishev-regex

Source: %name-%version.tar

%description
dzgrep prints the lines of standard input that match an extended
regular expression; with -g it also prints the contents and the
positions of every group. dzsubst performs a single substitution with
group references, like sed -E 's/RE/REPLACEMENT/'.
Laboratory work 6, Dzhakishev A.M., group KT-22-04.

%prep
%setup

%build
%make_build

%install
make install DESTDIR=%buildroot BINDIR=%_bindir

%check
make check

%files
%_bindir/dzgrep
%_bindir/dzsubst

%changelog
* Thu Dec 17 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 1.0-alt1
- Initial build
