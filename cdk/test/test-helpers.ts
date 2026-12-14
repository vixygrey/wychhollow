import * as fs from 'fs';
import * as path from 'path';
import * as cdk from 'aws-cdk-lib';

const CDK_JSON_PATH = path.resolve(__dirname, '../cdk.json');

/** Returns the one element of `items`, and fails the test unless there is exactly one. */
export function only<T>(items: readonly T[]): T {
  const [item] = items;
  if (items.length !== 1 || item === undefined) {
    throw new Error(`expected exactly one element, found ${items.length}`);
  }
  return item;
}

export function createTestApp(extraContext: Record<string, unknown> = {}): cdk.App {
  const cdkJson = JSON.parse(fs.readFileSync(CDK_JSON_PATH, 'utf8')) as {
    context?: Record<string, unknown>;
  };
  return new cdk.App({
    context: {
      ...(cdkJson.context ?? {}),
      ...extraContext,
    },
  });
}
