Name: dzhakishev-mvfile
Version: 1.0
Release: alt1

Summary: File move utility with full system call checking and fault injection tests (lab 7)
License: GPL-2.0-or-later
Group: File tools
Url: https://github.com/Amiran818/dzhakishev-mvfile

Source: %name-%version.tar

# strace нужен для тестов с внедрением ошибок в %check
BuildRequires: strace

%description
mvfile moves the contents of a file, checking every system call and
removing the incomplete target on any error; fops performs a series of
file operations with a progress log and handles SIGUSR1 and SIGUSR2.
The test suite injects faults into system calls with strace.
Laboratory work 7, Dzhakishev A.M., group KT-22-04.

%prep
%setup

%build
%make_build

%install
make install DESTDIR=%buildroot BINDIR=%_bindir

%check
make check faultcheck

%files
%_bindir/mvfile
%_bindir/fops

%changelog
* Thu Dec 17 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 1.0-alt1
- Initial build
