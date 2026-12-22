---
area: clients
paths: [clients/, docs/runbooks/]
anchored: false
---

# Clients

Requirements for the desktop and phone, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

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
