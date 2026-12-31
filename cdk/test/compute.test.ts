import { Match, Template } from 'aws-cdk-lib/assertions';
import {
  DATA_VOLUME_DEVICE_NAME,
  DATA_VOLUME_SIZE_GIB,
  ROOT_DEVICE_NAME,
  ROOT_VOLUME_SIZE_GIB,
} from '../lib/constructs/compute';
import { SELFHOST_TARGET_TAG_KEY, SELFHOST_TARGET_TAG_VALUE } from '../lib/constructs/deploy';
import {
  HOST_NAME,
  loadConfig,
  PROJECT_NAME,
  SSM_DEPLOY_SYSTEM_PATH_PARAM,
  SSM_SECRETS_PREFIX,
} from '../lib/props';
import { SelfhostStack } from '../lib/selfhost-stack';
import { createTestApp, only } from './test-helpers';

function synthMainTemplate(): Template {
  const app = createTestApp();
  const config = loadConfig('config.example.json');
  const stack = new SelfhostStack(app, 'WychHollowStack', {
    env: { account: config.accountId, region: config.awsRegion },
    config,
  });
  return Template.fromStack(stack);
}

describe('ComputeConstruct', () => {
  const template = synthMainTemplate();

  test('provisions t4g.medium LaunchTemplate with custom NixOS AMI, empty UserData, IMDSv2 hop limit 1, unlimited credits, and encrypted 30 GB gp3 root', () => {
    const config = loadConfig('config.example.json');

    template.resourceCountIs('AWS::EC2::LaunchTemplate', 1);
    template.hasResourceProperties('AWS::EC2::LaunchTemplate', {
      LaunchTemplateName: 'wychhollow-lt',
      LaunchTemplateData: {
        ImageId: config.amiId,
        InstanceType: 't4g.medium',
        CreditSpecification: { CpuCredits: 'unlimited' },
        Monitoring: { Enabled: false },
        MetadataOptions: {
          HttpTokens: 'required',
          HttpPutResponseHopLimit: 1,
          InstanceMetadataTags: 'disabled',
        },
        BlockDeviceMappings: [
          {
            DeviceName: ROOT_DEVICE_NAME,
            Ebs: {
              VolumeSize: ROOT_VOLUME_SIZE_GIB,
              VolumeType: 'gp3',
              Encrypted: true,
              DeleteOnTermination: true,
            },
          },
        ],
      },
    });

    // Zero UserData loader and zero Ubuntu SSM AMI parameter
    const ltResources = Object.values(template.findResources('AWS::EC2::LaunchTemplate'));
    expect(only(ltResources).Properties.LaunchTemplateData.UserData).toBeUndefined();
    const params = (template.toJSON().Parameters ?? {}) as Record<string, { Default?: string }>;
    const ubuntuParam = Object.values(params).find((p) => p.Default?.includes('canonical/ubuntu'));
    expect(ubuntuParam).toBeUndefined();
  });

  test('attaches standalone retained 40 GB encrypted gp3 /srv volume tagged wych-srv and associates retained Elastic IP', () => {
    template.resourceCountIs('AWS::EC2::Volume', 1);
    template.hasResource('AWS::EC2::Volume', {
      DeletionPolicy: 'Retain',
      UpdateReplacePolicy: 'Retain',
      Properties: {
        Size: DATA_VOLUME_SIZE_GIB,
        VolumeType: 'gp3',
        Encrypted: true,
        Tags: Match.arrayWith([
          { Key: 'DlmSnapshot', Value: 'daily' },
          { Key: 'Name', Value: `${HOST_NAME}-srv` },
        ]),
      },
    });

    template.resourceCountIs('AWS::EC2::VolumeAttachment', 1);
    template.hasResourceProperties('AWS::EC2::VolumeAttachment', {
      Device: DATA_VOLUME_DEVICE_NAME,
    });

    template.resourceCountIs('AWS::EC2::EIPAssociation', 1);
  });

  test('EC2 instance sets Name=wych, Project=wychhollow, and selfhost=server target tag', () => {
    template.hasResourceProperties('AWS::EC2::Instance', {
      Tags: Match.arrayWith([
        { Key: 'Name', Value: HOST_NAME },
        { Key: 'Project', Value: PROJECT_NAME },
        { Key: SELFHOST_TARGET_TAG_KEY, Value: SELFHOST_TARGET_TAG_VALUE },
      ]),
    });
  });

  test('EC2-WychHollow-Role has explicit S3 version-purge Deny, Nix cache read-only, isolated /secrets SSM grant, Route 53 ACME DNS-01, zero Bedrock, and zero replica bucket access', () => {
    template.hasResourceProperties('AWS::IAM::Role', {
      RoleName: 'EC2-WychHollow-Role',
      ManagedPolicyArns: Match.absent(),
    });

    const policies = template.findResources('AWS::IAM::Policy', {
      Properties: {
        Roles: [{ Ref: Match.stringLikeRegexp('^ComputeInstanceRole') }],
      },
    });
    const rolePolicies = Object.values(policies);
    expect(rolePolicies.length).toBeGreaterThanOrEqual(1);
    const policyJson = JSON.stringify(rolePolicies);

    template.hasResourceProperties('AWS::IAM::Policy', {
      Roles: [{ Ref: Match.stringLikeRegexp('^ComputeInstanceRole') }],
      PolicyDocument: {
        Statement: Match.arrayWith([
          // SSM Agent heartbeat, Run Command, and Session Manager only (HOST-6, HOST-13, IAM-3)
          Match.objectLike({
            Sid: 'SsmAgentRunCommandAndSessionManager',
            Effect: 'Allow',
            Action: [
              'ssm:UpdateInstanceInformation',
              'ssmmessages:CreateControlChannel',
              'ssmmessages:CreateDataChannel',
              'ssmmessages:OpenControlChannel',
              'ssmmessages:OpenDataChannel',
            ],
            Resource: '*',
          }),
          // Read-only Nix binary cache grant
          Match.objectLike({
            Sid: 'NixCacheReadObjects',
            Effect: 'Allow',
            Action: 's3:GetObject',
          }),
          Match.objectLike({
            Effect: 'Deny',
            Action: Match.arrayWith([
              's3:DeleteBucket',
              's3:DeleteObjectVersion',
              's3:PutBucketPolicy',
              's3:PutBucketVersioning',
              's3:PutLifecycleConfiguration',
            ]),
          }),
          // Dual-ARN SSM grant isolated strictly to /wychhollow/secrets
          Match.objectLike({
            Sid: 'ReadSelfhostRuntimeSecrets',
            Effect: 'Allow',
            Action: Match.arrayWith([
              'ssm:GetParameter',
              'ssm:GetParameters',
              'ssm:GetParametersByPath',
            ]),
            Resource: Match.arrayWith([
              'arn:aws:ssm:us-west-2:123456789012:parameter/wychhollow/secrets',
              'arn:aws:ssm:us-west-2:123456789012:parameter/wychhollow/secrets/*',
            ]),
          }),
          // Single-parameter read for Selfhost-Switch deploy path
          Match.objectLike({
            Sid: 'ReadSelfhostDeploySystemPath',
            Effect: 'Allow',
            Action: 'ssm:GetParameter',
            Resource:
              'arn:aws:ssm:us-west-2:123456789012:parameter/wychhollow/deploy/system-path',
          }),
          // Route 53 ACME DNS-01 restricted to _acme-challenge.* TXT
          Match.objectLike({
            Effect: 'Allow',
            Action: 'route53:ChangeResourceRecordSets',
            Condition: {
              'ForAllValues:StringLike': {
                'route53:ChangeResourceRecordSetsNormalizedRecordNames': ['_acme-challenge.*'],
              },
              'ForAllValues:StringEquals': {
                'route53:ChangeResourceRecordSetsRecordTypes': ['TXT'],
              },
            },
          }),
          // CloudWatch custom metrics scoped to WychHollow namespace
          Match.objectLike({
            Effect: 'Allow',
            Action: 'cloudwatch:PutMetricData',
            Condition: {
              StringEquals: { 'cloudwatch:namespace': 'WychHollow' },
            },
          }),
          // Read-only weekly digest telemetry (Cost Explorer + CloudWatch, the services decision)
          Match.objectLike({
            Sid: 'ReadDigestTelemetry',
            Effect: 'Allow',
            Action: [
              'ce:GetCostAndUsage',
              'ce:GetCostForecast',
              'cloudwatch:DescribeAlarms',
              'cloudwatch:GetMetricData',
            ],
            Resource: '*',
          }),
        ]),
      },
    });

    // Zero Bedrock, zero replica buckets, and zero client-only drive/archive access (the bedrock decision, the region decision, the file-storage decision)
    expect(policyJson.toLowerCase()).not.toContain('bedrock');
    expect(policyJson).not.toContain('ente-photos-replica');
    expect(policyJson).not.toContain('drive-replica');
    expect(policyJson).not.toContain('DriveBucket');
    expect(policyJson).not.toContain('ArchiveBucket');
  });

  test('EC2-WychHollow-Role reads no SSM parameter outside IAM-3 and attaches no managed policy', () => {
    const config = loadConfig('config.example.json');
    const parameterArn = (name: string): string =>
      `arn:aws:ssm:${config.awsRegion}:${config.accountId}:parameter${name}`;
    // IAM-3: the /wychhollow/secrets prefix and the one deploy parameter, nothing else.
    const allowedResources = new Set([
      parameterArn(SSM_SECRETS_PREFIX),
      parameterArn(`${SSM_SECRETS_PREFIX}/*`),
      parameterArn(SSM_DEPLOY_SYSTEM_PATH_PARAM),
    ]);
    // Every action that reads a parameter's value or history.
    const parameterReads = [
      'ssm:GetParameter',
      'ssm:GetParameters',
      'ssm:GetParametersByPath',
      'ssm:GetParameterHistory',
    ];

    const roleIds = Object.keys(
      template.findResources('AWS::IAM::Role', {
        Properties: { RoleName: 'EC2-WychHollow-Role' },
      }),
    );
    const roleId = only(roleIds);
    const role = template.findResources('AWS::IAM::Role')[roleId] as {
      Properties: { ManagedPolicyArns?: unknown; Policies?: { PolicyDocument: PolicyDocument }[] };
    };
    expect(role.Properties.ManagedPolicyArns).toBeUndefined();
    expect(JSON.stringify(template.toJSON())).not.toContain('AmazonSSMManagedInstanceCore');

    const attachedToRole = (roles: unknown): boolean =>
      Array.isArray(roles) &&
      roles.some((r) => JSON.stringify(r) === JSON.stringify({ Ref: roleId }));
    const documents: PolicyDocument[] = [
      ...(role.Properties.Policies ?? []).map((p) => p.PolicyDocument),
    ];
    for (const type of ['AWS::IAM::Policy', 'AWS::IAM::ManagedPolicy']) {
      for (const resource of Object.values(template.findResources(type))) {
        const { Properties: props } = resource as {
          Properties: { Roles?: unknown; PolicyDocument: PolicyDocument };
        };
        if (attachedToRole(props.Roles)) {
          documents.push(props.PolicyDocument);
        }
      }
    }
    expect(documents.length).toBeGreaterThanOrEqual(1);

    const statements = documents.flatMap((d) => d.Statement);
    for (const statement of statements) {
      if (statement.Effect !== 'Allow') {
        continue;
      }
      // An Allow with NotAction or NotResource could grant a parameter read by omission.
      expect(statement.NotAction).toBeUndefined();
      expect(statement.NotResource).toBeUndefined();
      const actions = toList(statement.Action);
      const readsParameters = actions.some((action) => {
        if (typeof action !== 'string') {
          throw new Error(`statement ${String(statement.Sid)} has an unresolved action`);
        }
        return parameterReads.some((read) => iamPatternMatches(action, read));
      });
      if (!readsParameters) {
        continue;
      }
      for (const resource of toList(statement.Resource)) {
        if (typeof resource !== 'string' || !allowedResources.has(resource)) {
          throw new Error(
            `statement ${String(statement.Sid)} lets the instance role read SSM parameters at ${JSON.stringify(resource)}, outside IAM-3's /wychhollow/secrets and ${SSM_DEPLOY_SYSTEM_PATH_PARAM}`,
          );
        }
      }
    }
  });
});

interface PolicyStatementJson {
  Sid?: string;
  Effect: string;
  Action?: unknown;
  NotAction?: unknown;
  Resource?: unknown;
  NotResource?: unknown;
}

interface PolicyDocument {
  Statement: PolicyStatementJson[];
}

function toList(value: unknown): unknown[] {
  if (value === undefined) {
    return [];
  }
  return Array.isArray(value) ? value : [value];
}

/** Whether an IAM action pattern (with `*` and `?` wildcards, case-insensitive) covers `action`. */
function iamPatternMatches(pattern: string, action: string): boolean {
  const escaped = pattern
    .split('')
    .map((c) => (c === '*' ? '.*' : c === '?' ? '.' : c.replace(/[.+^${}()|[\]\\]/g, '\\$&')))
    .join('');
  return new RegExp(`^${escaped}$`, 'i').test(action);
}
