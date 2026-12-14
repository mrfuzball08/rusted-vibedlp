Name:           vibedlp
Version:        %{vibedlp_version}
Release:        1%{?dist}
Summary:        Desktop video and audio downloads with yt-dlp
License:        GPL-3.0-or-later
URL:            https://github.com/mrfuzball08/rusted-vibedlp
Source0:        vibedlp-%{version}-rpm-input.tar.gz
ExclusiveArch:  x86_64
Requires:       yt-dlp
Requires:       /usr/bin/ffmpeg
Requires:       /usr/bin/ffprobe
Requires:       fontconfig
Requires:       libxkbcommon
Requires:       libX11
Requires:       libXcursor
Requires:       libXi
Requires:       libXrandr
Requires:       libwayland-client
Requires:       xdg-utils
Requires:       xdg-desktop-portal
Recommends:     (xdg-desktop-portal-gtk or xdg-desktop-portal-kde or zenity)

%description
VibeDLP downloads video, audio and playlists through a Spanish desktop interface.

%prep
%setup -q -c -T -a 0

%install
bash packaging/linux/install.sh "%{buildroot}%{_prefix}" vibedlp

%files
%{_bindir}/vibedlp
%{_datadir}/applications/io.github.mrfuzball08.VibeDLP.desktop
%{_datadir}/metainfo/io.github.mrfuzball08.VibeDLP.metainfo.xml
%{_datadir}/icons/hicolor/scalable/apps/io.github.mrfuzball08.VibeDLP.svg
%license %{_datadir}/licenses/vibedlp/LICENSE
