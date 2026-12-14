# ADR-0024: The CDK app takes the estate's TypeScript strictness except `exactOptionalPropertyTypes` and `verbatimModuleSyntax`

**Status:** Accepted
**Date:** 2026-12-14, in UTC
**Refs:** [#128](https://github.com/vixygrey/wychhollow/issues/128), Quickening ADR-0010

## Context

The estate's TypeScript projects compile with `strict` plus `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `forceConsistentCasingInFileNames`, and `verbatimModuleSyntax` (Quickening ADR-0010).
Wychhollow's CDK app in `cdk/` had `strict` and none of the five.
It is a CommonJS app: `cdk.json` runs it with `ts-node`, and Jest runs its tests through `ts-jest`.

Measured on 2026-12-14 with TypeScript 6.0.3, `aws-cdk-lib` 2.279.0, and `tsc --noEmit` on `cdk/`, turning each option on alone:

- `noImplicitOverride` and `forceConsistentCasingInFileNames`: no errors.
- `noUncheckedIndexedAccess`: 7 errors, all in Wychhollow's code: an unchecked first public subnet, the domain's first label, and two test lookups.
- `exactOptionalPropertyTypes`: 9 errors. Seven come from `aws-cdk-lib`'s own types: its `Bucket` class is not assignable to its own `IBucket` interface (`isWebsite`), nor `Vpc` to `IVpc` (`vpnGatewayId`), because the classes declare optional properties as `T | undefined` and the interfaces as `T`.
- `verbatimModuleSyntax`: 234 errors, because the option refuses ECMAScript `import` and `export` in a CommonJS module.

## Decision

- `cdk/tsconfig.json` turns on `noUncheckedIndexedAccess`, `noImplicitOverride`, and `forceConsistentCasingInFileNames`, and the code they flagged checks its values instead of assuming them.
- `exactOptionalPropertyTypes` stays off while `aws-cdk-lib`'s classes are not assignable to their own interfaces under it. Turn it on when a release fixes that.
- `verbatimModuleSyntax` stays off while the app is CommonJS. Moving to ECMAScript modules would put the tests on Jest's experimental VM-modules support, through `ts-jest`'s ESM mode, for no change in what the app synthesizes.

## Consequences

Index lookups in the CDK app and its tests are checked, and a missing public subnet now fails synthesis with a message instead of an `undefined` deep inside a template.
Optional properties can still be set to `undefined` explicitly, and type-only imports are not marked as such, unlike in the estate's other TypeScript projects.
Each `aws-cdk-lib` update is a chance to retry `exactOptionalPropertyTypes`; nothing does that automatically.

## Alternatives considered

- **Every option, with casts or `// @ts-expect-error` at the `aws-cdk-lib` boundaries:** satisfies the list, but silences the compiler at every construct that passes a bucket or a VPC.
- **Rewrite the imports as `import x = require(...)`:** satisfies `verbatimModuleSyntax` in CommonJS, but rewrites 177 import and export statements into a form no other estate project or the CDK documentation uses.
- **Move the app to ECMAScript modules:** the estate's default, but Jest's ESM support is still experimental, and `ts-node`'s ESM loader is a separate path from the one `cdk.json` uses today.
