# Runbook: Break-Glass Shell Through SSM Session Manager

- **Traces:** `HOST-13`, `HOST-6`, `IAM-3`, [nixos-host](../decisions/nixos-host.md), [vpn](../decisions/vpn.md)
- **When:** WireGuard is broken or `wg0` is down, so the VPN-only `sshd` on `10.8.0.1:2222` can't be reached; or another runbook, such as [lost-device.md](lost-device.md), needs a shell on the host.

The host's SSM agent connects out to AWS over HTTPS, so it doesn't need `wg0`, an open inbound port, or an SSH key.
`services.amazon-ssm-agent.enable = true` in `nix/hosts/server/default.nix` keeps it on, and the flake's `server-invariants` check fails if it is turned off.
The instance role gives the agent only `ssm:UpdateInstanceInformation` and the four `ssmmessages` channel actions, which Session Manager and Run Command need, and no managed policy (`cdk/lib/constructs/compute.ts`).

A Session Manager shell runs as `ssm-user`, which has passwordless `sudo`, so anyone who may start a session on the instance is root on it.
Only the owner's administrator access may start one; the CI deploy role may only send the `Selfhost-Switch` document.

## 1. Prerequisites

- An IAM Identity Center sign-in with administrator access to the host's account.
  These steps use a profile named `wychhollow-admin` for it in `~/.aws/config`; use your own profile name.
- On the desktop: AWS CLI v2 and the [Session Manager plugin for the AWS CLI](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html).
- On the phone, where the plugin doesn't run: a browser, using the console in section 3.

## 2. Open a Shell from the Desktop

```bash
aws sso login --profile wychhollow-admin
INSTANCE_ID="$(aws ec2 describe-instances \
  --profile wychhollow-admin --region us-west-2 \
  --filters Name=tag:Name,Values=wych Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].InstanceId' --output text)"
aws ssm start-session --profile wychhollow-admin --region us-west-2 --target "${INSTANCE_ID}"
```

The prompt opens as `ssm-user`; `whoami` prints `ssm-user`.
Prefix each command that needs root with `sudo`.
Type `exit` to end the session.

## 3. Open a Shell from the Phone

1. Sign in to the AWS access portal in the phone's browser, and open the host's account with administrator access.
2. Open **Systems Manager › Session Manager**, choose **Start session**, select the instance named `wych`, and choose **Start session**.
3. The browser shell runs as `ssm-user`, the same as the desktop's.

## 4. Bring WireGuard Back

Run these in the session:

```bash
sudo systemctl status wireguard-wg0.service selfhost-secrets.service
sudo journalctl -b -u wireguard-wg0.service -u selfhost-secrets.service --no-pager | tail -n 50
sudo wg show wg0
```

- If `selfhost-secrets.service` failed, `wg0` has no keys: fix the cause the journal names (for example, a missing parameter under `/wychhollow/secrets/wireguard/`), then `sudo systemctl restart selfhost-secrets.service wireguard-wg0.service`.
- If `wg0` failed after a deploy, roll back to the previous generation from the desktop, signed in as in section 2:

  ```bash
  aws ssm send-command --profile wychhollow-admin --region us-west-2 \
    --document-name Selfhost-Switch \
    --parameters Action=rollback \
    --targets Key=tag:selfhost,Values=server
  ```

- If a peer's key no longer matches its device, the spare peer `10.8.0.4`, whose configuration is stored offline, still connects.

Check from a client that `wg0` passes traffic again (`ping 10.8.0.1`) before ending the session.

## 5. Staging Check (`HOST-13`)

On staging, never production:

1. Open a session as in section 2 and run `sudo systemctl stop wireguard-wg0.service`; `ip link show wg0` reports that the device doesn't exist.
2. End that session and open a new one the same way.
   `whoami` must print `ssm-user`.
3. Run `sudo systemctl start wireguard-wg0.service` and check that `sudo wg show wg0` lists the peers again.

Record the date and the result.
