# Runbook: Mail Sign-In with TOTP and Per-Device App Passwords

- **Traces:** `HARDEN-9`, `HARDEN-10`, `CLIENT-8`, `HARDEN-4`, [services](../decisions/services.md), [public-surface](../decisions/public-surface.md)
- **When:** at first deploy, before go-live; after each restore of Stalwart's data; and whenever a device gets a new mail client.

Mail sign-in is public over IMAPS, SMTP submission, JMAP, CalDAV, and CardDAV at `mail.example.com`.
Stalwart asks for a TOTP code in one place only, the sign-in form of its OAuth server, which the web admin uses.
Once the owner's account has TOTP, Stalwart fails every password sign-in over the other protocols, even with the right password, because they have no place for a code ([Stalwart: two-factor authentication](https://stalw.art/docs/auth/authentication/2fa/)).
Mail, calendar, and contact clients then sign in with app passwords, which skip TOTP and are revoked one at a time ([Stalwart: app passwords](https://stalw.art/docs/auth/authentication/app-password/)).

TOTP and app passwords are account state in Stalwart's data store under `/srv/stalwart`, not settings in `nix/hosts/server/services/stalwart.nix`, so no deploy sets them.
They come back with each restore of Stalwart's data, and section 4 checks that they did.

Until section 1 is done, the owner's password alone signs in over every protocol, so finish sections 1 to 3 before the mail hostname goes live.

## 1. Turn on TOTP for the Owner's Account (`HARDEN-9`)

1. Connect the desktop to WireGuard; the web admin answers only on the VPN.
2. Open `https://mail.example.com/` and sign in as the owner.
   If the owner's account doesn't exist yet, sign in as the fallback administrator `admin` (its password is SSM `/wychhollow/secrets/stalwart/admin_password`), create the account with a password your secret manager generates, and sign in as the owner.
3. In the Account Manager, open **Account › Credentials › Password** and turn on two-factor authentication.
4. Scan the QR code with the authenticator app on the phone, and confirm with the code it shows.
5. Save the TOTP secret (the `otpauth://totp/...` URL, or the base32 secret in it) in your Git-synced secret manager and on the offline escrow sheet ([crypt-key-escrow.md](crypt-key-escrow.md)).
   If the phone is lost, the desktop makes codes from it, which [lost-device.md](lost-device.md) needs.
6. Sign out, then sign in again twice: once with the password and no code, which must fail, and once with the password and the current code, which must succeed.
   This is `HARDEN-9`'s check; run it on production.

## 2. Create One App Password per Device (`CLIENT-8`)

1. Signed in as the owner, open **Credentials** in the Account Manager.
2. Create an app password with the description `phone`.
   Stalwart shows the secret once: save it straight into the phone's entry in your secret manager.
3. Create a second app password with the description `desktop`, and save it into the desktop's entry the same way.
4. Check that the account holds exactly these two app passwords, and delete any other.
5. Set up each device's mail, calendar, and contact clients with its own app password, as [clients/mail-calendar-contacts.md](../../clients/mail-calendar-contacts.md) says.
   Never copy one device's app password to the other.
6. Sign in once from each client, then read the host's Stalwart journal over the VPN (`journalctl -u stalwart.service --since "-15 min"`) and check that each sign-in names that device's app password.
   This is `CLIENT-8`'s check.

## 3. Check That the Owner's Password Fails Everywhere Else (`HARDEN-10`)

Run this from outside the VPN: turn WireGuard off on the device you test from, and test against the public hostname `mail.example.com`.

Auto-ban (`HARDEN-4`) blocks an address after 5 failed sign-ins in 15 minutes, and this check fails 10 on purpose.
Make at most 4 failed attempts in any 15 minutes.
If the address is blocked anyway, connect to WireGuard and remove it from the blocked addresses in the web admin's settings.

Replace `owner@example.com` with the owner's account name.
Each command below asks for the password instead of taking it on the command line, so it stays out of shell history.
Run each one twice: first enter the owner's password alone, then the owner's password followed at once by the current TOTP code.
Every run must fail as shown.

| Protocol | Command | Expected result |
|---|---|---|
| IMAP | `curl --user owner@example.com imaps://mail.example.com/` | `curl: (67) Login denied` |
| SMTP submission | `curl --user owner@example.com smtps://mail.example.com:465 --mail-from owner@example.com --mail-rcpt owner@example.com --upload-file /dev/null` | `curl: (67) Login denied` |
| JMAP | `curl --user owner@example.com -o /dev/null -w '%{http_code}\n' https://mail.example.com/jmap/session` | `401` |
| CalDAV | `curl --user owner@example.com -X PROPFIND -H 'Depth: 0' -o /dev/null -w '%{http_code}\n' https://mail.example.com/dav/cal/` | `401` |
| CardDAV | `curl --user owner@example.com -X PROPFIND -H 'Depth: 0' -o /dev/null -w '%{http_code}\n' https://mail.example.com/dav/card/` | `401` |

Then run each command once more with the desktop's app password, which must succeed (exit code `0` for IMAP and SMTP, and `200` or `207` for the HTTP ones).
That shows the failures above came from the password, not from a blocked address or a wrong hostname.

Record the date and the result of each run with the go-live or restore drill.

## 4. After Each Restore of Stalwart's Data

1. Sign in to the web admin over the VPN as the owner, with the password and the current code.
2. Check that **Account › Credentials › Password** shows two-factor authentication on, and that **Credentials** lists exactly the `phone` and `desktop` app passwords.
   If the restored data predates either, do sections 1 and 2 again before the mail hostname takes traffic.
3. Run section 3 again.
   `HARDEN-10` requires it after go-live and after each restore of Stalwart's data.

## Revoking an App Password

A lost or stolen device's app password is deleted under **Credentials**, as [lost-device.md](lost-device.md) says.
Deleting it doesn't change the owner's password or the other device's app password.
