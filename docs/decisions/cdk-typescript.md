---
status: accepted
date: 2026-12-14
area: cdk
scope: repo
---

# CDK TypeScript strictness

The CDK app takes the estate's TypeScript strictness except `exactOptionalPropertyTypes` and `verbatimModuleSyntax`, over taking every option or none.
The checks that work with `aws-cdk-lib` and CommonJS catch real mistakes.
The cost is two options left off until their blockers go.

## Decision

- `cdk/tsconfig.json` turns on `noUncheckedIndexedAccess`, `noImplicitOverride` and `forceConsistentCasingInFileNames`.
- `exactOptionalPropertyTypes` stays off while `aws-cdk-lib`'s classes aren't assignable to their own interfaces under it.
- `verbatimModuleSyntax` stays off while the app is CommonJS.

## Options considered

- **All but two (chosen):** the strictness that works today.
- **Every option:** `aws-cdk-lib` fails to type-check, and the tests would move to Jest's experimental ESM support.

## Consequences

- A release of `aws-cdk-lib` that fixes its types turns `exactOptionalPropertyTypes` on.

## History

- 2026-12-14: decided as ADR-0024; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0024-cdk-typescript-strictness.md).
- 2026-12-19: moved from ADR-0024 to this topic file (#149).
