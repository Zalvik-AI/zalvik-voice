# Developer preview release

The browser workstation is available for preview. The local macOS installer targets Apple Silicon with macOS 14 or later. The app bundle is ad-hoc signed. A clean-machine install and Apple notarization remain unverified. Python 3.11 or later, FFmpeg, and permitted model files are provisioned separately. Windows, Linux, Android, physical iOS and iPadOS devices, and Docker are outside the verified release scope.

1. Confirm publication rights for the source, history, assets, weights and dependencies. Verify the reviewed source on a clean machine. Preserve third-party notices and the AGPL-3.0 corresponding-source obligations when distributing artifacts.
2. Tag the reviewed source. Run the manual release workflow against that tag. Use that exact build's checksum and archive. Release asset signing and supported platforms must match the actual build.
3. Publish the approved GitHub asset to the matching tag in the established Zalvik AI organization repository. Run `cd web && npm run release:verify` without GitHub credentials. The check fetches the asset and compares its byte count and SHA-256 with the update manifest.
4. Set `NEXT_PUBLIC_VOICE_DOWNLOAD_ENABLED=1` in the intended Vercel environment only after the public asset verifies. The website build checks it again before exposing the download. Enable the preview first, verify the link and asset, then roll forward to production.

The public website currently opens the browser preview while the installer is unavailable. The build gate does not update the asset, publish a release, or modify account settings.
