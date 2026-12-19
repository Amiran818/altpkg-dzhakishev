%def_enable total

Name: dzhakishev-i18n
Version: 1.0
Release: alt1

Summary: Demo program dzhello with gettext translations (lab 9)
Summary(ru_RU.UTF-8): Демонстрационная программа dzhello с переводами gettext (ЛР9)
License: GPL-2.0-or-later
Group: Development/Other
Url: https://github.com/Amiran818/dzhakishev-i18n

Source: %name-%version.tar

BuildRequires: gettext-tools

%description
dzhello prints a few lines of text and a line with a counter; all
messages are translated with gettext, the counter line uses plural
forms. The "total" switch of this package (--enable-total) adds a line
with the total number of files.
Laboratory work 9, Dzhakishev A.M., group KT-22-04.

%description -l ru_RU.UTF-8
dzhello выводит несколько строк текста и строку со счётчиком; все
сообщения переводятся средствами gettext, для счётчика используются
формы множественного числа. Переключатель total (--enable-total)
добавляет итоговую строку с общим числом файлов.

%prep
%setup

%build
%autoreconf
%configure %{subst_enable total}
%make_build

%install
%makeinstall_std

%files
%_bindir/dzhello
%_datadir/locale/*/LC_MESSAGES/dzhello.mo

%changelog
* Sat Dec 19 2026 Amir Dzhakishev <dzhakishev@altlinux.org> 1.0-alt1
- Initial build
