Name:           zalvik-voice
Version:        1.0.0
Release:        1%{?dist}
Summary:        Local-First AI Audio & Voice Workstation

License:        AGPL-3.0-only
URL:            https://zalvik-voice.vercel.app
Requires:       python3 >= 3.11, ffmpeg

%description
Zalvik Voice provides private text-to-speech, voice cloning, offline ASR
transcription, video dubbing, stem separation, and multi-track timeline editing.

%install
mkdir -p %{buildroot}/opt/zalvik-voice/backend %{buildroot}/opt/zalvik-voice/scripts
mkdir -p %{buildroot}/usr/bin %{buildroot}/usr/share/applications %{buildroot}/usr/share/icons/hicolor/scalable/apps
cp -r backend/*.py %{buildroot}/opt/zalvik-voice/backend/
cp scripts/desktop_companion.py %{buildroot}/opt/zalvik-voice/scripts/
cp platforms/linux/zalvik-voice.desktop %{buildroot}/usr/share/applications/
cp assets/branding/linux/hicolor/scalable/apps/zalvik-voice.svg %{buildroot}/usr/share/icons/hicolor/scalable/apps/zalvik-voice.svg
printf '#!/usr/bin/env bash\nexec python3 /opt/zalvik-voice/scripts/desktop_companion.py "$@"\n' > %{buildroot}/usr/bin/zalvik-voice
chmod +x %{buildroot}/usr/bin/zalvik-voice

%files
%license LICENSE NOTICE
/opt/zalvik-voice/
/usr/bin/zalvik-voice
/usr/share/applications/zalvik-voice.desktop
/usr/share/icons/hicolor/scalable/apps/zalvik-voice.svg
