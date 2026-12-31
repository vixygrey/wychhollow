# Client Setup: Mail, Calendars, and Contacts

- **Traces:** `CLIENT-8`, `HARDEN-10`, `SVC-4`, [services](../docs/decisions/services.md)
- **Scope:** the mail, calendar, and contact clients on the phone and the desktop, which sign in to Stalwart at `mail.example.com`.

## One App Password per Device

Each device signs in with its own Stalwart app password, never with the owner's account password (`CLIENT-8`).

| Device | App password description | Where its secret lives |
|---|---|---|
| Phone | `phone` | The phone's entry in your Git-synced secret manager |
| Desktop | `desktop` | The desktop's entry in your Git-synced secret manager |

[docs/runbooks/mail-sign-in.md](../docs/runbooks/mail-sign-in.md) creates both.
Every client on a device (mail, calendar, contacts, and tasks) uses that device's app password, and no other device holds it, so revoking one device leaves the other signed in ([docs/runbooks/lost-device.md](../docs/runbooks/lost-device.md)).

The owner's account password signs in only to the web admin, with a TOTP code.
Over IMAP, SMTP, JMAP, CalDAV, and CardDAV, Stalwart refuses it even when it is right (`HARDEN-10`), so a client that asks for "the password" gets the app password.

## Endpoints

Every client uses the owner's account name as its user name and the device's app password as its password.

| Service | Endpoint | Security |
|---|---|---|
| Incoming mail (IMAP) | `mail.example.com`, port `993` | TLS from the start |
| Outgoing mail (SMTP submission) | `mail.example.com`, port `465` (or `587` with STARTTLS) | TLS; sign-in required |
| JMAP | `https://mail.example.com/jmap/session` (found through `/.well-known/jmap`) | HTTPS |
| Calendars and tasks (CalDAV) | `https://mail.example.com/dav/cal/` (found through `/.well-known/caldav` or the `_caldavs._tcp` SRV record) | HTTPS |
| Contacts (CardDAV) | `https://mail.example.com/dav/card/` (found through `/.well-known/carddav` or the `_carddavs._tcp` SRV record) | HTTPS |

These paths are public, so the clients work with or without WireGuard.
A client that discovers its settings needs only the account name, the hostname, and the app password.

## Setting Up a Device

1. Take the device's app password from its own entry in your secret manager.
2. Add the mail account with the endpoints above, entering the app password where the client asks for a password.
3. Add the calendar and contact accounts the same way, with the same app password.
4. Send a test message, and create a test event and contact, to see each client sign in and sync.

If a client offers to sign in through OAuth instead, the device then holds a refresh token in place of an app password, which `CLIENT-8` doesn't allow: choose the password sign-in and give it the app password.
