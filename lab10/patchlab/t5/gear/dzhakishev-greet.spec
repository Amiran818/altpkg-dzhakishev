Name: dzhakishev-greet
Version: 1.0
Release: alt2

Summary: Training program greet for the patch workflow (lab 10)
Summary(ru_RU.UTF-8): Учебная программа greet для работы с патчами (ЛР10)
License: GPL-2.0-or-later
Group: Development/Other

Source: %name-%version.tar
Patch0: greet-1.0-version.patch

%description
greet prints a greeting for every name given on the command line.
Laboratory work 10, Dzhakishev A.M., group KT-22-04.

%prep
%setup
%autopatch -p1

%build
%make_build CFLAGS="%optflags"

%install
%makeinstall_std PREFIX=%_prefix

%files
%_bindir/greet
%_man1dir/greet.1*

%changelog
* Sat Dec 19 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 1.0-alt2
- Added patch: --version option and manual page.

* Sat Dec 19 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 1.0-alt1
- Initial build
