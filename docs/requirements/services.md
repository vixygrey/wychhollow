---
area: services
paths: [nix/hosts/server/services/]
anchored: false
---

# Services

Requirements for the services on the host, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

The host replaces commercial Git hosting, mail, photo backup, push notifications, RSS, and shell history sync, each through standard protocols and reachable only as the network area allows.

## Requirements

- **SVC-1:** `soft-serve` MUST host the private repositories, the secrets sync repository, the Obsidian vault, and the `chezmoi` dotfiles, over SSH on `10.8.0.1:22` and HTTPS at `git.`, with `git-daemon` off and anonymous access denied.
  Check: over WireGuard both succeed, and a connection to the Elastic IP on port 22 fails.
- **SVC-2:** The devices MUST each have their own `soft-serve` user, a collaborator only on the repositories it needs, so deleting the user revokes a lost device.
  Check: the phone's user can push to the secrets and vault repositories and is refused on `chezmoi`.
- **SVC-3:** The `pre-receive` hook MUST refuse force pushes to, and deletion of, the default branch of the secrets, vault, and `chezmoi` repositories.
  Check: the hook test in `nix flake check`.
- **SVC-4:** The Stalwart 1.x mail server MUST serve SMTP, submission, IMAPS, JMAP, CalDAV with VTODO task lists, and CardDAV, with a default task list provisioned.
  Check: clients find the endpoints through `/.well-known/` or SRV records and sync events, contacts, and tasks.
- **SVC-5:** The Stalwart mail server MUST keep message bodies and attachments in the mail blob bucket, and metadata and indexes in RocksDB under `/srv`.
  Check: mail from an external provider lands in the bucket and reads over JMAP and IMAPS.
- **SVC-6:** The outbound mail MUST relay through Amazon SES and be signed by SES Easy DKIM only, and DNS MUST publish MX, SPF, DMARC, DKIM, MAIL FROM, and SRV records.
  Check: mail to an external recipient passes SPF, DKIM, and DMARC alignment.
- **SVC-7:** The Ente `museum` server MUST run as an API only, at `photos-api.`, on the shared PostgreSQL and the photo bucket, with no web app and no public albums.
  Check: the mobile and desktop apps upload over WireGuard, and `photos.` and `albums.` exist in neither DNS nor the proxy.
- **SVC-8:** The Ente server MUST read its secrets from `/run/secrets`, send login codes through the local Stalwart, and reach S3 with the instance profile unless that is shown not to work.
  Check: the dated result of the instance profile test in design §4.12, with a History line in ente-s3-auth if the fallback is needed.
- **SVC-9:** The ntfy server MUST deny access by default, let anyone write to `up*` topics for UnifiedPush, and load its users, access rules, and tokens only from `/run/secrets/ntfy.env`.
  Check: unauthenticated reads and writes to other topics get 401 or 403, an anonymous post to `/up1234567890` succeeds, and no token is in `/nix/store`.
- **SVC-10:** The `server` user MUST only write to `alerts` and `digest`, the `desktop` token only to `agents` and `alerts`, and the owner's phone user MUST read them.
  Check: a post with each token is delivered, and one to another topic is refused.
- **SVC-11:** The Miniflux server MUST serve RSS at `rss.` with its own database on the shared PostgreSQL, and offer its native API and the Fever and Google Reader APIs.
  Check: the desktop client syncs through the native API and the mobile client through Fever or Google Reader.
- **SVC-12:** The Atuin server MUST sync shell history at `atuin.` with its own database on the shared PostgreSQL, and close registration once the owner's account exists.
  Check: a new registration is refused, and a desktop shell syncs over WireGuard.

## Non-goals

- Real-time collaborative document editing.
- A bookmark server; bookmarks live in the Obsidian vault.
- Public sign-ups or single sign-on for other people.

## Related decisions

- [Services](../decisions/services.md)
- [Mail storage](../decisions/mail-storage.md)
- [Ente S3 authentication](../decisions/ente-s3-auth.md)
- [Certificates](../decisions/certificates.md)
- [Secrets](../decisions/secrets.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: SVC-2, SVC-3, SVC-4, SVC-5, SVC-6, SVC-7, SVC-8, SVC-9, SVC-11, and SVC-12 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/services.md).
