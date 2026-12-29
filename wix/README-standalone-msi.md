# Publishing the standalone Windows MSI

Increase one of the first three fields in `app/version.txt` for every changed
published release. MSI ignores the fourth field when finding related products.
Changing only ProductCode at the same version creates parallel registrations
and can leave the previous, equal-version executable in place. The package now
rejects a different product with the same version; reopening the original MSI
still supports maintenance and repair.

Publish `Moonlight.msi` without changing its filename. Keep older releases in
versioned directories, rather than renaming their MSI files. Windows Installer
records the original package filename; reopening a renamed package for repair
can fail during `RegisterProduct` with errors 1316 and 1603 (secure repair).

Place `scripts/Install-Moonlight.cmd` and `scripts/install-windows-msi.ps1` next
to the published MSI. The launcher reads the registered package filename for
the MSI's ProductCode and caches a copy with that name under the current user's
`.moonlight-installer/packages` directory. This also handles installations
originally made from an older, renamed copy. The cache is outside AppData so a
packaged shell and the Windows Installer service see the same physical path.

The launcher keeps detailed logs in `Moonlight-install-logs` next to the
script, reports installation status, and leaves its console open. It does not
disable Windows Installer security policy or bypass administrator approval.

Validate publication by upgrading an existing installation, repeating the
installation, and running the launcher against a renamed copy. Verify the
installed executable's version and SHA-256 against the release build.
