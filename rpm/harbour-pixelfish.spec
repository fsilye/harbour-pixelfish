Name:       harbour-pixelfish

%define _binary_payload w2.xzdio
%define __provides_exclude_from ^%{_datadir}/.*$

Summary:    PixelFish, a Pixelfed client
Version:    0.10.0
Release:    1
Group:      Qt/Qt
License:    GPLv3
URL:        https://github.com/fsilye/harbour-pixelfish#readme
Source0:    %{name}-%{version}.tar.bz2
Requires:   sailfish-version >= 5.2.0.22
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   nemo-qml-plugin-configuration-qt5
Requires:   amber-web-authorization

BuildRequires:  qt5-qttools-linguist
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  pkgconfig(Qt5Multimedia)
BuildRequires:  pkgconfig(Qt5Concurrent)
BuildRequires:  pkgconfig(zlib)
BuildRequires:  pkgconfig(nemonotifications-qt5)
BuildRequires:  pkgconfig(openssl)
BuildRequires:  desktop-file-utils

%description
PixelFish is a native Sailfish OS client for Pixelfed, the free and
decentralized network for sharing photos. It is built on Tooter.

%if "%{?vendor}" == "chum"
PackageName: PixelFish
Type: desktop-application
Categories:
 - Network
 - Graphics
PackagerName: Frank Paul Silye
Custom:
 - Repo: https://github.com/fsilye/harbour-pixelfish
PackageIcon: https://raw.githubusercontent.com/fsilye/harbour-pixelfish/master/icons/256x256/harbour-pixelfish.png
Url:
 - Bugtracker: https://github.com/fsilye/harbour-pixelfish/issues
Links:
  Homepage: https://github.com/fsilye/harbour-pixelfish
  Bugtracker: https://github.com/fsilye/harbour-pixelfish/issues
%endif

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5 VERSION=%{version} RELEASE=%{release}

%make_build

%install
%qmake5_install

desktop-file-install --delete-original       \
  --dir %{buildroot}%{_datadir}/applications             \
   %{buildroot}%{_datadir}/applications/%{name}.desktop

%files
%defattr(-,root,root,-)
%{_bindir}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
