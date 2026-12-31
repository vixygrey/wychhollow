# Runbook: Cut Off a Lost or Stolen Device

- **Traces:** `CLIENT-9`, `CLIENT-10`, `IAM-9`, `CLIENT-8`, `SVC-2`, `SVC-10`, `HOST-13`, [secrets](../decisions/secrets.md), [vpn](../decisions/vpn.md), [file-storage](../decisions/file-storage.md)
- **When:** the phone or the desktop is lost or stolen, or you can't rule out that someone else used it.
- **Target:** sections 1 to 7 finish within 2 hours of starting (`CLIENT-9`). Section 8 follows as soon as you can.

The lost device holds six kinds of access, and sections 1 to 6 end each one: the owner's IAM Identity Center sessions, its Stalwart app password, its ntfy token, its `soft-serve` user, its Atuin server session, and its WireGuard peer.
Everything here runs from the other device, partly through a Session Manager shell on the host ([break-glass.md](break-glass.md), `HOST-13`).
No step changes `nix/` or needs a CI deploy: each one changes an SSM parameter, a service's own state, or Identity Center, and the host takes the change when the shell restarts a unit.

Sections 1 to 3 come first because those services face the internet; sections 4 and 5 are reachable only over WireGuard, which section 6 closes last.

## 0. Start

1. Write down the start time in UTC.
2. Set the lost device's name, `phone` or `desktop`; its WireGuard address is `10.8.0.2` for the phone and `10.8.0.3` for the desktop.
3. On the remaining device, sign in to IAM Identity Center with administrator access to the host's account.
   These steps use a profile named `wychhollow-admin`; in Termux on the phone, sign in with `aws sso login --profile wychhollow-admin --use-device-code`.
4. Open a break-glass shell on the host, as [break-glass.md](break-glass.md) says.
   Keep it open until section 7.

## 1. End the Owner's IAM Identity Center Sessions

1. In the IAM Identity Center console, open **Users**, choose the owner, open **Active sessions**, select every session, and choose **End sessions** ([AWS: end active sessions](https://docs.aws.amazon.com/singlesignon/latest/userguide/end-active-sessions.html)).
   The lost device can no longer get new role credentials; the remaining device signs in again when it next needs to.
2. Ending a session doesn't end the role credentials the device already holds, which last up to each permission set's session duration: 8 hours for `BedrockInvoke` and `DriveSync`, 4 hours for `ArchiveWrite`, and whatever the administrator permission set sets.
   To cut those off now, add this statement to the inline policy of each permission set assigned to the owner (**Permission sets**, the set, **Inline policy**, **Edit**), with the current UTC time in place of the example, and let Identity Center update the account:

   ```json
   {
     "Sid": "RevokeSessionsIssuedBeforeLoss",
     "Effect": "Deny",
     "Action": "*",
     "Resource": "*",
     "Condition": { "DateLessThan": { "aws:TokenIssueTime": "2026-01-01T00:00:00Z" } }
   }
   ```

   Edit the administrator permission set last: once it applies, your own credentials are refused too.
   Then sign in again on the remaining device, as in section 0, so the rest of this runbook runs on credentials issued after that time, and reopen the break-glass shell if it closed.
   Remove the statement from each set once its session duration has passed.
3. If the lost device holds the owner's Identity Center MFA device, delete that MFA device under the owner's **MFA devices** and register a new one on the remaining device.
4. If the phone uses the `wychhollow-phone-drive` fallback IAM user (`IAM-9`), delete its access key as [termux-rclone.md](../../clients/mobile/termux-rclone.md) says in section 5, "Lost or Compromised Phone Response".

## 2. Delete Its Stalwart App Password

1. On the remaining device, connect to WireGuard and sign in to the web admin at `https://mail.example.com/` as the owner, with the password and the current TOTP code.
   If the authenticator was on the lost phone, make the code on the desktop from the TOTP secret you saved in [mail-sign-in.md](mail-sign-in.md), section 1.
2. Under **Credentials**, delete the app password described with the lost device's name (`CLIENT-8`).
   The other device's app password keeps working.
3. If the authenticator was on the lost phone, replace the TOTP secret under **Account › Credentials › Password**, and save the new one as [mail-sign-in.md](mail-sign-in.md) section 1 says.

## 3. Revoke Its ntfy Token

**Desktop.** Its token is the provisioned `desktop` token, SSM `/wychhollow/secrets/ntfy/desktop_token`.
Replace the value: when ntfy restarts it deletes a provisioned token that is no longer in its configuration, so the old token stops working.
On the remaining device:

```bash
umask 077
TOKEN_FILE="$(mktemp)"
printf 'tk_%s' "$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 29)" >"${TOKEN_FILE}"
aws ssm put-parameter --profile wychhollow-admin --region us-west-2 \
  --name /wychhollow/secrets/ntfy/desktop_token --type SecureString --overwrite \
  --value "file://${TOKEN_FILE}"
```

Save the new token in your secret manager for the replacement desktop, then `rm -f "${TOKEN_FILE}"`.
In the break-glass shell:

```bash
sudo systemctl restart selfhost-secrets.service ntfy-sh.service
```

**Phone.** The phone's ntfy app reads `alerts`, `digest`, and `agents` as an ntfy user (`SVC-10`).
In the break-glass shell, list the tokens and remove each one the phone holds:

```bash
sudo -u ntfy-sh ntfy token list
sudo -u ntfy-sh ntfy token remove <user> <token>
```

If the phone signed in with the `admin` user's password instead, replace that password: run `sudo -u ntfy-sh ntfy user hash` in the shell, enter a new password from your secret manager, write the hash it prints to SSM `/wychhollow/secrets/ntfy/admin_password_hash` the same way as the token above, and restart `selfhost-secrets.service` and `ntfy-sh.service`.

## 4. Delete Its `soft-serve` User

**Phone.** From the desktop, connected to WireGuard and using the owner's admin key:

```bash
ssh -p 22 git.example.com user list
ssh -p 22 git.example.com user delete <phone-user>
```

**Desktop.** The desktop held the owner's admin SSH key, which is both `soft-serve`'s admin key and the host `sshd`'s authorized key, so replace it from the phone first.
In Termux, connected to WireGuard:

```bash
pkg install -y openssh
ssh-keygen -t ed25519 -f ~/.ssh/wych-admin -C wych-admin
for name in soft-serve/admin_ssh_pubkey ssh/admin_authorized_keys; do
  aws ssm put-parameter --profile wychhollow-admin --region us-west-2 \
    --name "/wychhollow/secrets/${name}" --type SecureString --overwrite \
    --value "file://${HOME}/.ssh/wych-admin.pub"
done
```

In the break-glass shell, run `sudo systemctl restart selfhost-secrets.service soft-serve.service`; `sshd` reads the new authorized key at the next sign-in.
Then, in Termux:

```bash
ssh -i ~/.ssh/wych-admin -p 22 git.example.com user info admin
ssh -i ~/.ssh/wych-admin -p 22 git.example.com user remove-pubkey admin "<the old desktop public key>"
ssh -i ~/.ssh/wych-admin -p 22 git.example.com user delete <desktop-user>
```

The old key stays on the `admin` user in `soft-serve`'s database until `remove-pubkey` takes it off, so that step is needed even after the new key takes over.
Move the admin key to the replacement desktop once it is set up.

## 5. End Its Atuin Server Session

Atuin's client can end only its own session, so end all of the owner's sessions on the server and sign in again on the remaining device.
In the break-glass shell, with the owner's Atuin user name:

```bash
sudo -u atuin psql -d atuin -c "DELETE FROM sessions WHERE user_id = (SELECT id FROM users WHERE username = '<owner>');"
```

On the remaining device, run `atuin login -u <owner>` with the password and key from your secret manager, then `atuin sync`.
History already on the lost device stays readable there; this ends only its access to the server.

## 6. Remove Its WireGuard Peer

The host loads each peer's public key from SSM at boot (`nix/hosts/server/wireguard.nix`), so the peer goes from both the SSM parameter and the running interface.

1. On the remaining device, delete the peer's parameter:

   ```bash
   aws ssm delete-parameter --profile wychhollow-admin --region us-west-2 \
     --name "/wychhollow/secrets/wireguard/peer_<device>_pubkey"
   ```

2. In the break-glass shell, find the key on the lost device's address, remove it, and remove its file under `/run/secrets` so a restart of `wg0` doesn't add it back:

   ```bash
   sudo wg show wg0 allowed-ips
   sudo wg set wg0 peer "<public key on 10.8.0.2/32 or 10.8.0.3/32>" remove
   sudo rm -f "/run/secrets/wg-peer-<device>-pubkey"
   sudo wg show wg0 allowed-ips
   ```

3. A replacement device gets a new key pair, never the lost one's.
   Before `scripts/seed-secrets.sh` runs again, replace `.secrets/wireguard/peer_<device>.pub` with the new device's key, or it writes the old one back.

## 7. Check and Stop the Clock

| Access | Check | Expected |
|---|---|---|
| Identity Center | The owner's **Active sessions** | Only sessions started after section 1 |
| Stalwart | **Credentials** in the Account Manager | Only the other device's app password |
| ntfy | `curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer <old token>" -d test https://ntfy.example.com/agents` | `401` |
| `soft-serve` | `ssh -p 22 git.example.com user list` | No user for the lost device |
| Atuin | `sudo -u atuin psql -d atuin -c "SELECT count(*) FROM sessions;"` | `1`, the remaining device's new session |
| WireGuard | `sudo wg show wg0 allowed-ips` | No peer on the lost device's address |

Write down the end time.
It must be within 2 hours of the start.
End the break-glass session with `exit`.

## 8. Replace the Crypt Keys (`CLIENT-10`)

Both devices hold `drive-crypt`'s password and salt, and only the desktop holds `archive-crypt`'s.
Replace `drive-crypt`'s after losing either device, and `archive-crypt`'s too after losing the desktop.
`rclone crypt` can't change the keys of data it has written, so each remote's data is copied into a new crypt remote with new keys, and the old copy is deleted.

Old ciphertext outlives the deletion as noncurrent versions: 30 days in the drive bucket and its replica, and in the archive bucket until each version's 365-day Object Lock retention ends and the lifecycle rule expires it a day later.
Until then the old keys still decrypt those versions for anyone who can read the bucket, which section 1 has taken from the lost device.

Each new copy goes under a new short prefix in the same bucket, one per key generation (`g2`, then `g3`).
A name that short can never decrypt as a crypt name, so the old remote doesn't see the new copy even when the old remote is the bucket's root.

### 8.1 `drive-crypt`

On a device with `DriveSync`, preferably the desktop:

1. Stop the scheduled `bisync` ([rclone-sync.md](rclone-sync.md), section 3).
2. Make a new password and salt as [crypt-key-escrow.md](crypt-key-escrow.md) section 1.1 says, and save both in your secret manager and on the escrow sheet.
3. Add a remote for the new copy to `~/.config/rclone/rclone.conf`, with each value obscured by `rclone obscure`:

   ```ini
   [drive-crypt-new]
   type = crypt
   remote = drive-s3:<bucket-prefix>-drive/g2
   filename_encryption = standard
   directory_name_encryption = true
   password = REPLACE_WITH_RCLONE_OBSCURED_NEW_DRIVE_PASSWORD
   password2 = REPLACE_WITH_RCLONE_OBSCURED_NEW_DRIVE_SALT
   ```

4. Copy and check:

   ```bash
   rclone copy drive-crypt: drive-crypt-new: --progress
   rclone cryptcheck drive-crypt: drive-crypt-new:
   ```

   `cryptcheck` must report no differences.
5. Delete the old copy: everything in the bucket outside the new prefix.

   ```bash
   rclone delete drive-s3:<bucket-prefix>-drive --exclude "/g2/**" --dry-run
   rclone delete drive-s3:<bucket-prefix>-drive --exclude "/g2/**"
   ```

   Deletes don't replicate, so delete the old copy in the replica too, with administrator access:

   ```bash
   aws s3 rm s3://<bucket-prefix>-drive-replica/ --recursive --exclude "g2/*" \
     --profile wychhollow-admin --region us-east-2 --dryrun
   aws s3 rm s3://<bucket-prefix>-drive-replica/ --recursive --exclude "g2/*" \
     --profile wychhollow-admin --region us-east-2
   ```

6. In `rclone.conf`, give `[drive-crypt]` the new `remote`, `password`, and `password2`, and delete `[drive-crypt-new]`.
   Do the same on the other device ([termux-rclone.md](../../clients/mobile/termux-rclone.md), section 3).
7. On the desktop, run the one-time `--resync` again ([rclone-sync.md](rclone-sync.md), section 2), because `bisync`'s listings belong to the old copy, then start the schedule again.

### 8.2 `archive-crypt` (Desktop Lost)

On the replacement desktop, with `ArchiveWrite`:

1. Make a new password and salt and save them, as in 8.1, then add `[archive-crypt-new]` with `remote = archive-s3:<bucket-prefix>-archive/g2` and the other settings of `[archive-crypt]`.
2. Thaw the old copy from Deep Archive, which takes about 48 hours at the `Bulk` tier and is billed per GB ([archive-restore.md](archive-restore.md), section 4):

   ```bash
   rclone backend restore archive-crypt: -o priority=Bulk -o lifetime=14
   rclone backend restore-status archive-crypt:
   ```

   Wait until every object reports `RESTORED`.
3. Copy and check:

   ```bash
   rclone copy archive-crypt: archive-crypt-new: --s3-storage-class DEEP_ARCHIVE --progress
   rclone cryptcheck archive-crypt: archive-crypt-new:
   ```

4. Delete the old copy.
   `ArchiveWrite` denies every delete, so use administrator access:

   ```bash
   aws s3 rm s3://<bucket-prefix>-archive/ --recursive --exclude "g2/*" \
     --profile wychhollow-admin --region us-west-2 --dryrun
   aws s3 rm s3://<bucket-prefix>-archive/ --recursive --exclude "g2/*" \
     --profile wychhollow-admin --region us-west-2
   ```

   This leaves delete markers; Object Lock keeps each old version until its retention ends, and this runbook never bypasses governance retention.
   Deep Archive bills the old versions until they expire, beside the new copy.
5. Give `[archive-crypt]` the new `remote`, `password`, and `password2`, and delete `[archive-crypt-new]`.

### 8.3 Escrow

Update your secret manager and the offline escrow sheet with each new password and salt, and run the checklist in [crypt-key-escrow.md](crypt-key-escrow.md), section 4.

## 9. Staging Drill (`CLIENT-9`'s Check)

Run this on staging, never production, to show the runbook cuts a device off within 2 hours.

1. Set up a test device:
   - a WireGuard client with the spare peer's key, on `10.8.0.4`;
   - a test `soft-serve` user, `drill`;
   - an ntfy token for it, made in the break-glass shell with `sudo -u ntfy-sh ntfy token add --label drill server`;
   - a Stalwart app password described `drill`;
   - an Atuin sign-in;
   - a test IAM Identity Center user, signed in with `aws sso login` and holding role credentials for a permission set.
2. From the test device, check that each of the six works.
3. Write down the start time, and run sections 1 to 7 against the test device: the test user in section 1, `drill` in sections 2 to 4, and the spare peer (`peer_spare_pubkey`, `wg-peer-spare-pubkey`) in section 6.
   In section 3, remove the drill token the way the phone's is removed.
4. From the test device, check that each fails:

   | Access | Check from the test device | Expected |
   |---|---|---|
   | Identity Center | `rm -rf ~/.aws/cli/cache`, then `aws s3 ls s3://<bucket-prefix>-drive --profile <drill-profile>` | Fails; the session has ended |
   | Stalwart | `curl --user <account> imaps://mail.example.com/` with the `drill` app password | `curl: (67) Login denied` |
   | ntfy | `curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer <drill token>" -d test https://ntfy.example.com/alerts` | `401` |
   | `soft-serve` | `ssh -p 22 git.example.com info` with the `drill` user's key | Refused |
   | Atuin | `atuin sync` | Fails as unauthorized |
   | WireGuard | `ping -c 3 10.8.0.1` | No reply |

   Run the `soft-serve` and Atuin checks right after sections 4 and 5, while the test device still has WireGuard, so their failures come from the revocation and not from the missing peer.
5. Write down the end time: every check must fail within 2 hours of the start.
6. Put the spare peer's key back in SSM, remove the inline policy statements from section 1, and delete the test user.
