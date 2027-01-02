# aws-lbc-stack

A Crossplane Configuration package that installs the AWS Load Balancer Controller Helm chart with automated AWS Pod Identity for IAM permissions.

## Overview

`aws-lbc-stack` renders a Helm release for the AWS Load Balancer Controller and an AWS Pod Identity for automated IAM setup. The controller manages AWS Elastic Load Balancers for Kubernetes Ingress and Service resources.

## Features

- **Helm release**: Installs the AWS Load Balancer Controller chart with stable defaults
- **AWS Pod Identity**: Automatically provisions IAM role with the official ALB controller policy
- **Deletion ordering**: Usage resource ensures IAM cleanup happens after chart removal
- **Required clusterName**: The chart requires the EKS cluster name
- **Default namespace**: Installs to `kube-system` by default

## Prerequisites

- Crossplane installed in the cluster
- Crossplane providers:
  - `provider-helm` (^v1)
  - `provider-kubernetes` (>=v1, used for optional explicit CRD lifecycle management)
- Crossplane configurations:
  - `aws-pod-identity` (^v0)
- Crossplane functions:
  - `function-auto-ready` (^v0)

## Quick Start

```yaml
apiVersion: pkg.crossplane.io/v1
kind: Configuration
metadata:
  name: aws-lbc-stack
spec:
  package: ghcr.io/hops-ops/aws-lbc-stack:latest
```

```yaml
apiVersion: aws.hops.ops.com.ai/v1alpha1
kind: LBCStack
metadata:
  name: aws-load-balancer-controller
  namespace: example-env
spec:
  clusterName: my-eks-cluster
  aws:
    region: us-east-1
```

## Configuration Options

| Field | Description | Default |
|-------|-------------|---------|
| `clusterName` | Name of the EKS cluster (required) | - |
| `aws.region` | AWS region (required) | - |
| `aws.vpcId` | VPC ID of the EKS cluster (required when pods can't reach IMDS — the EKS default with IMDSv2 hop-limit=1) | - |
| `aws.rolePrefix` | Prefix for the IAM role name | `""` |
| `aws.permissionsBoundaryArn` | ARN of IAM permissions boundary | `""` |
| `aws.tags` | Custom tags for AWS resources | `{}` |
| `namespace` | Namespace for the Helm release | `kube-system` |
| `name` | Helm release name | XR metadata.name |
| `helmProviderConfigRef` | Reference to Helm ProviderConfig | `{name: clusterName, kind: ProviderConfig}` |
| `kubernetesProviderConfigRef` | Opt in to managing the exact CRDs bundled with the default chart | Omitted |
| `awsProviderConfigRef` | Reference to AWS ProviderConfig | `{name: "default", kind: ProviderConfig}` |
| `labels` | Labels applied to all resources | `{hops.ops.com.ai/managed: "true"}` |
| `values` | Helm values merged with defaults | `{}` |
| `overrideAllValues` | Helm values replacing all defaults | `{}` |

## Default Helm Values

The chart is installed with these default values:

```yaml
fullnameOverride: aws-load-balancer-controller
nameOverride: aws-load-balancer-controller
clusterName: <from spec.clusterName>
```

## Development

```bash
make render
make validate
make test
```

## Import an existing pod identity

Use `spec.aws.podIdentity` to set the existing PodIdentity composite name, IAM role name and EKS association ID. Start with identity management policies set to Observe. Supply the complete inline policies and managed policy ARNs that the role should have when you enable Update. An explicit empty list replaces that policy set. Omitting either list retains the stack's defaults. Pin the current controller chart with `spec.chartVersion` to test the chart upgrade separately.

Match the cluster, namespace and service account to the existing association. Transfer the existing writer before enabling updates and verify the same role and association IDs after reconciliation. The stack keeps managing its PodIdentity and its deletion dependency. [Import example](examples/lbcstacks/import-identity.yaml)

## Controller CRD upgrades

Helm installs CRDs from the chart only on initial installation. To let the stack own the matching upgradeable definitions, provide `spec.kubernetesProviderConfigRef` for the same target cluster as `helmProviderConfigRef`. The stack adopts or creates the seven upstream CRDs, waits for the observed bundle version and target provider references to be established, and then installs or updates the controller chart. While waiting, an existing Helm release retains its observed provider and chart values, and its existing PodIdentity retains its observed identity configuration. CRD management policies exclude deletion even when the stack is deleted. An explicit older chart pin leaves existing managed CRDs observe-only and preserves the pinned chart. Configure the Kubernetes provider to create, observe and update target-cluster CRDs.

When changing the stack chart default, regenerate `functions/render/005-crd-bundle.yaml.gotmpl` with `python scripts/render-crd-bundle.py` (requires PyYAML). CI checks the vendored definitions against the exact upstream chart archive.
