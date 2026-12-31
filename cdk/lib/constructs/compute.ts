import * as cdk from 'aws-cdk-lib';
import * as ec2 from 'aws-cdk-lib/aws-ec2';
import * as iam from 'aws-cdk-lib/aws-iam';
import * as s3 from 'aws-cdk-lib/aws-s3';
import { Construct } from 'constructs';
import {
  CLOUDWATCH_NAMESPACE,
  HOST_NAME,
  PROJECT_NAME,
  SelfhostConfig,
  SSM_DEPLOY_SYSTEM_PATH_PARAM,
  SSM_SECRETS_PREFIX,
} from '../props';
import { SELFHOST_TARGET_TAG_KEY, SELFHOST_TARGET_TAG_VALUE } from './deploy';
import { buildAcmeDns01Statements } from './secrets';

export const ROOT_DEVICE_NAME = '/dev/xvda';
export const ROOT_VOLUME_SIZE_GIB = 30;
export const DATA_VOLUME_SIZE_GIB = 40;
// Attachment slot of the retained /srv volume. The host identifies the volume by this name
// (amazon-ec2-utils udev symlink), and nix/hosts/server/srv.nix asserts it matches.
export const DATA_VOLUME_DEVICE_NAME = '/dev/sdf';

export interface ComputeConstructProps {
  readonly config: SelfhostConfig;
  readonly vpc: ec2.IVpc;
  readonly securityGroup: ec2.ISecurityGroup;
  readonly eipAllocationId: string;
  readonly hostedZoneId: string;
  readonly primaryBuckets: readonly s3.IBucket[];
  readonly nixCacheBucket: s3.IBucket;
}

export class ComputeConstruct extends Construct {
  public readonly role: iam.Role;
  public readonly launchTemplate: ec2.LaunchTemplate;
  public readonly instance: ec2.CfnInstance;
  public readonly dataVolume: ec2.Volume;
  public readonly dataVolumeAttachment: ec2.CfnVolumeAttachment;
  public readonly eipAssociation: ec2.CfnEIPAssociation;

  constructor(scope: Construct, id: string, props: ComputeConstructProps) {
    super(scope, id);

    const {
      config,
      vpc,
      securityGroup,
      eipAllocationId,
      hostedZoneId,
      primaryBuckets,
      nixCacheBucket,
    } = props;
    const publicSubnet = vpc.publicSubnets[0];
    if (publicSubnet === undefined) {
      throw new Error(
        'ComputeConstruct needs a VPC with a public subnet for the instance and its data volume; the VPC passed in has none',
      );
    }

    this.role = new iam.Role(this, 'InstanceRole', {
      roleName: 'EC2-WychHollow-Role',
      assumedBy: new iam.ServicePrincipal('ec2.amazonaws.com'),
      description:
        'Least-privilege EC2 instance profile for wych (explicit S3 version-purge deny, Nix cache read-only, zero Bedrock access)',
    });

    // SSM Agent: heartbeat, Run Command for Selfhost-Switch (HOST-6), and the Session Manager
    // break-glass shell (HOST-13), granted inline in place of the AWS managed policy
    // AmazonSSMManagedInstanceCore, which also allows ssm:GetParameter and ssm:GetParameters on
    // every parameter and so breaks IAM-3. These are the actions AWS lists for an instance profile
    // with minimal Session Manager permissions:
    // https://docs.aws.amazon.com/systems-manager/latest/userguide/getting-started-create-iam-instance-profile.html
    // SSM Agent 3.3.40.0 and later receives Run Command documents over the same ssmmessages
    // channel whenever it may, so no ec2messages action is granted:
    // https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-setting-up-messageAPIs.html
    // Selfhost-Switch reads its one parameter through ReadSelfhostDeploySystemPath below.
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'SsmAgentRunCommandAndSessionManager',
        effect: iam.Effect.ALLOW,
        actions: [
          'ssm:UpdateInstanceInformation',
          'ssmmessages:CreateControlChannel',
          'ssmmessages:CreateDataChannel',
          'ssmmessages:OpenControlChannel',
          'ssmmessages:OpenDataChannel',
        ],
        resources: ['*'],
      }),
    );

    const bucketArns = primaryBuckets.map((b) => b.bucketArn);
    const bucketObjectArns = primaryBuckets.map((b) => `${b.bucketArn}/*`);

    // Primary server-accessed S3 buckets R/W (zero permissions on replica, drive, or archive buckets)
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'PrimaryS3ObjectRw',
        effect: iam.Effect.ALLOW,
        actions: ['s3:GetObject', 's3:PutObject', 's3:DeleteObject', 's3:AbortMultipartUpload'],
        resources: bucketObjectArns,
      }),
    );

    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'PrimaryS3BucketList',
        effect: iam.Effect.ALLOW,
        actions: ['s3:ListBucket', 's3:ListBucketMultipartUploads', 's3:GetBucketLocation'],
        resources: bucketArns,
      }),
    );

    // Read-only access to the private Nix binary cache for Selfhost-Switch (the nixos-host decision)
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'NixCacheReadObjects',
        effect: iam.Effect.ALLOW,
        actions: ['s3:GetObject'],
        resources: [`${nixCacheBucket.bucketArn}/*`],
      }),
    );

    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'NixCacheListBucket',
        effect: iam.Effect.ALLOW,
        actions: ['s3:ListBucket', 's3:GetBucketLocation'],
        resources: [nixCacheBucket.bucketArn],
      }),
    );

    // Explicit Deny preventing a compromised host from purging versioned objects or disabling versioning
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'ExplicitDenyS3VersionAndBucketDestruction',
        effect: iam.Effect.DENY,
        actions: [
          's3:DeleteObjectVersion',
          's3:PutBucketVersioning',
          's3:PutLifecycleConfiguration',
          's3:PutBucketPolicy',
          's3:DeleteBucket',
        ],
        resources: [...bucketArns, ...bucketObjectArns],
      }),
    );

    // Dual-ARN SSM grant scoped strictly to runtime secrets prefix (/wychhollow/secrets)
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'ReadSelfhostRuntimeSecrets',
        effect: iam.Effect.ALLOW,
        actions: ['ssm:GetParameter', 'ssm:GetParameters', 'ssm:GetParametersByPath'],
        resources: [
          `arn:aws:ssm:${config.awsRegion}:${config.accountId}:parameter${SSM_SECRETS_PREFIX}`,
          `arn:aws:ssm:${config.awsRegion}:${config.accountId}:parameter${SSM_SECRETS_PREFIX}/*`,
        ],
      }),
    );

    // Single-parameter read for Selfhost-Switch deploy store path
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'ReadSelfhostDeploySystemPath',
        effect: iam.Effect.ALLOW,
        actions: ['ssm:GetParameter'],
        resources: [
          `arn:aws:ssm:${config.awsRegion}:${config.accountId}:parameter${SSM_DEPLOY_SYSTEM_PATH_PARAM}`,
        ],
      }),
    );

    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'DecryptSsmSecureStrings',
        effect: iam.Effect.ALLOW,
        actions: ['kms:Decrypt'],
        resources: ['*'],
        conditions: {
          StringEquals: {
            'kms:ViaService': `ssm.${config.awsRegion}.amazonaws.com`,
          },
        },
      }),
    );

    // Condition-scoped Route 53 ACME DNS-01 (_acme-challenge.* TXT only, the certificates decision & the services decision)
    for (const stmt of buildAcmeDns01Statements(hostedZoneId)) {
      this.role.addToPolicy(stmt);
    }

    // CloudWatch custom heartbeat & disk metrics scoped strictly to WychHollow namespace
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'PublishSelfhostCloudWatchMetrics',
        effect: iam.Effect.ALLOW,
        actions: ['cloudwatch:PutMetricData'],
        resources: ['*'],
        conditions: {
          StringEquals: {
            'cloudwatch:namespace': CLOUDWATCH_NAMESPACE,
          },
        },
      }),
    );

    // Read-only telemetry for the weekly wych digest (Cost Explorer + CloudWatch, the services decision)
    this.role.addToPolicy(
      new iam.PolicyStatement({
        sid: 'ReadDigestTelemetry',
        effect: iam.Effect.ALLOW,
        actions: [
          'ce:GetCostAndUsage',
          'ce:GetCostForecast',
          'cloudwatch:GetMetricData',
          'cloudwatch:DescribeAlarms',
        ],
        resources: ['*'],
      }),
    );

    // Custom flake-built NixOS ARM64 AMI with virtualisation.amazon-init.enable = false.
    // No UserData loader: all configuration updates arrive via CI binary cache + Selfhost-Switch.
    this.launchTemplate = new ec2.LaunchTemplate(this, 'LaunchTemplate', {
      launchTemplateName: `${PROJECT_NAME}-lt`,
      instanceType: ec2.InstanceType.of(ec2.InstanceClass.T4G, ec2.InstanceSize.MEDIUM),
      machineImage: ec2.MachineImage.genericLinux({
        [config.awsRegion]: config.amiId,
      }),
      securityGroup,
      role: this.role,
      requireImdsv2: true,
      httpPutResponseHopLimit: 1,
      instanceMetadataTags: false,
      cpuCredits: ec2.CpuCredits.UNLIMITED,
      detailedMonitoring: false,
      blockDevices: [
        {
          deviceName: ROOT_DEVICE_NAME,
          volume: ec2.BlockDeviceVolume.ebs(ROOT_VOLUME_SIZE_GIB, {
            volumeType: ec2.EbsDeviceVolumeType.GP3,
            encrypted: true,
            deleteOnTermination: true,
          }),
        },
      ],
    });

    // Standalone retained 40 GB encrypted gp3 data volume mounted at /srv (the instance decision).
    // Lives independently of the instance so deliberate AMI rebuilds reattach existing state.
    this.dataVolume = new ec2.Volume(this, 'SrvDataVolume', {
      availabilityZone: publicSubnet.availabilityZone,
      size: cdk.Size.gibibytes(DATA_VOLUME_SIZE_GIB),
      volumeType: ec2.EbsDeviceVolumeType.GP3,
      encrypted: true,
      removalPolicy: cdk.RemovalPolicy.RETAIN,
    });
    cdk.Tags.of(this.dataVolume).add('Name', `${HOST_NAME}-srv`);
    cdk.Tags.of(this.dataVolume).add('DlmSnapshot', 'daily');

    this.instance = new ec2.CfnInstance(this, 'Instance', {
      availabilityZone: publicSubnet.availabilityZone,
      subnetId: publicSubnet.subnetId,
      launchTemplate: {
        launchTemplateId: this.launchTemplate.launchTemplateId,
        version: this.launchTemplate.versionNumber,
      },
      tags: [
        { key: 'Name', value: HOST_NAME },
        { key: 'Project', value: PROJECT_NAME },
        { key: SELFHOST_TARGET_TAG_KEY, value: SELFHOST_TARGET_TAG_VALUE },
      ],
    });

    this.dataVolumeAttachment = new ec2.CfnVolumeAttachment(this, 'SrvVolumeAttachment', {
      device: DATA_VOLUME_DEVICE_NAME,
      instanceId: this.instance.ref,
      volumeId: this.dataVolume.volumeId,
    });

    this.eipAssociation = new ec2.CfnEIPAssociation(this, 'ElasticIpAssociation', {
      allocationId: eipAllocationId,
      instanceId: this.instance.ref,
    });
  }
}
