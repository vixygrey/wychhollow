---
status: accepted
date: 2026-12-10
area: aws
scope: repo
---

# Bedrock

The desktop calls Bedrock directly, signed in through IAM Identity Center, and the instance has no Bedrock permissions, over calling it through the server.
Model access stays with the person using it, and a compromised host can't run up model costs.
The cost is an `aws sso login` on the desktop.

## Decision

- The desktop signs in with `aws sso login` to a `BedrockInvoke` permission set allowing `bedrock:InvokeModel`, `InvokeModelWithResponseStream`, and the `Converse` actions where the tool uses them.
- Resources are the inference-profile ARNs and the foundation-model ARNs in each destination region.
- A separate AWS Budget filters on Bedrock spend, and the weekly digest highlights it.

## Options considered

- **Desktop with Identity Center (chosen):** short-lived credentials, no host permissions.
- **A proxy on the host:** one more service, and model access on the internet-facing machine.
- **A static IAM key on the desktop:** long-lived credentials to leak.

## Consequences

- Bedrock is unavailable from the phone.

## History

- 2026-12-10: decided as ADR-0004 (D4); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0004-bedrock-via-desktop-sso.md).
- 2026-12-19: moved from ADR-0004 to this topic file (#149).
