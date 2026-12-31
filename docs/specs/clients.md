---
spec: clients
paths: [clients/, docs/runbooks/]
anchored: false
---

# Clients

Requirements for the desktop and phone, in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets out.

## Purpose

The owner's files are encrypted on their own devices before they reach S3, and the desktop reaches Bedrock without the host.

## Requirements

- **CLIENT-1:** The devices MUST reach S3 directly over HTTPS through two `rclone crypt` remotes, `drive-crypt` and `archive-crypt`, each encrypting file and directory names with its own password and salt.
  Check: listing either bucket shows only encrypted names and ciphertext.
- **CLIENT-2:** The desktop MUST sync documents both ways every 10 minutes with `rclone bisync`, refusing a run that would delete more than 10% of the synced files, and keeping both copies on a conflict.
  Check: a first `--resync` and later runs sync cleanly, and a simulated conflict keeps both copies.
- **CLIENT-3:** When a device's sync fails, the device MUST post to ntfy `alerts` with a token only that device holds.
  Check: a forced failure sends an alert.
- **CLIENT-4:** The desktop media MUST stay out of the sync and be reached on demand by `rclone mount` or `rclone copy`.
  Check: review of the sync's filter in `clients/desktop/`.
- **CLIENT-5:** The archives MUST be uploaded in Deep Archive, and restored with `rclone backend restore` before they are copied back.
  Check: an archive uploaded, restored, and downloaded matches the original.
- **CLIENT-6:** The phone MUST only copy and list on demand from `drive-crypt`, with no background sync and no access to the archive.
  Check: review of `clients/mobile/termux-rclone.md`.
- **CLIENT-7:** The desktop AI tools MUST call Amazon Bedrock directly with short-lived IAM Identity Center credentials.
  Check: the desktop CLI invokes a configured inference profile with the SSO profile.
- **CLIENT-8:** The clients on the phone and the desktop MUST sign in to Stalwart for mail, calendars, and contacts with an app password whose description is that device's name, `phone` or `desktop`, and that no other device holds.
  Why: [services](../decisions/services.md).
  Check: demonstration: on production, each device's clients sign in, Stalwart's log names that device's app password for each, and the account holds no other app password.
- **CLIENT-9:** `docs/runbooks/lost-device.md` MUST let the owner cut off a lost or stolen device within 2 hours of starting it, deploy included, using only the other device or HOST-13's shell: it removes the device's peer from the host's WireGuard configuration, deletes its `soft-serve` user, and revokes its ntfy token, its Stalwart app password, its Atuin server session, and the owner's IAM Identity Center sessions.
  Why: [secrets](../decisions/secrets.md) and [vpn](../decisions/vpn.md).
  Check: demonstration: a drill on staging, with a test device on the spare's peer at `10.8.0.4` and a test Identity Center user, after which the test device fails each of those six within 2 hours.
- **CLIENT-10:** `docs/runbooks/lost-device.md` MUST say how to replace the password and salt of `drive-crypt`, and of `archive-crypt` when the desktop is lost, by copying each remote's data into a crypt remote with the new ones and deleting the old copy.
  Why: [file-storage](../decisions/file-storage.md).
  Check: inspection: the runbook has those steps for both remotes.

## Non-goals

- Sharing files with other people, or managing them in a browser.
- A photo gallery on the web; Ente is reached through its apps.
- Client apps the repository chooses; it documents protocols and endpoints only.

## Related decisions

- [File storage](../decisions/file-storage.md)
- [Secrets](../decisions/secrets.md)
- [Bedrock](../decisions/bedrock.md)
- [Client docs](../decisions/client-docs.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: CLIENT-1, CLIENT-3, CLIENT-4, CLIENT-5, and CLIENT-7 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/clients.md).
- 2026-12-31: CLIENT-8, CLIENT-9, and CLIENT-10 added, because nothing required cutting off a lost device (#214); [the old text](https://github.com/vixygrey/wychhollow/blob/e4e7bb4b82da80301420347713616a971bac7bf5/docs/specs/clients.md).
