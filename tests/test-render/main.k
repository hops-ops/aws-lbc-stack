import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1
import models.k8s.apimachinery.pkg.apis.meta.v1 as metav1

# ==============================================================================
# Unit tests for aws LBCStack XRD
# ==============================================================================


# CRD adoption is opt-in. A Helm Release must stay at its observed version
# until every bundled CRD is established and observed at the bundle version.
_crds = [
    {name = "albtargetcontrolconfigs.elbv2.k8s.aws", resourceName = "aws-load-balancer-controller-crd-3b589a161ba9a1cc"}
    {name = "globalaccelerators.aga.k8s.aws", resourceName = "aws-load-balancer-controller-crd-ee9a98153b634499"}
    {name = "ingressclassparams.elbv2.k8s.aws", resourceName = "aws-load-balancer-controller-crd-8afefebd09ce2e0f"}
    {name = "targetgroupbindings.elbv2.k8s.aws", resourceName = "aws-load-balancer-controller-crd-593de6d98d09be37"}
    {name = "listenerruleconfigurations.gateway.k8s.aws", resourceName = "aws-load-balancer-controller-crd-711a289a8ea380b1"}
    {name = "loadbalancerconfigurations.gateway.k8s.aws", resourceName = "aws-load-balancer-controller-crd-b671ed8a7fd1e303"}
    {name = "targetgroupconfigurations.gateway.k8s.aws", resourceName = "aws-load-balancer-controller-crd-1d4f00c0636a3ee0"}
]
_crdXR = {
    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
    kind = "LBCStack"
    metadata.name = "aws-load-balancer-controller"
    spec = {
        clusterName = "test-cluster"
        kubernetesProviderConfigRef = {name = "test-kubernetes", kind = "ProviderConfig"}
        aws.region = "us-east-1"
    }
}
_oldRelease = {
    apiVersion = "helm.m.crossplane.io/v1beta1"
    kind = "Release"
    metadata = {
        name = "aws-load-balancer-controller"
        annotations = {"crossplane.io/composition-resource-name" = "helm-release-alb"}
    }
    spec = {
        providerConfigRef = {name = "test-cluster", kind = "ProviderConfig"}
        forProvider = {
            chart = {name = "aws-load-balancer-controller", version = "3.5.0"}
            namespace = "kube-system"
            values = {clusterName = "test-cluster"}
        }
    }
    status.conditions = [{type = "Ready", status = "True"}, {type = "Synced", status = "True"}]
}
_oldIdentity = {
    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
    kind = "PodIdentity"
    metadata = {
        name = "aws-load-balancer-controller"
        annotations = {"crossplane.io/composition-resource-name" = "pod-identity"}
    }
    spec = {
        clusterName = "test-cluster"
        region = "us-east-1"
        providerConfigRef = {name = "old-aws", kind = "ProviderConfig"}
        serviceAccount = {name = "aws-load-balancer-controller", namespace = "kube-system"}
        inlinePolicy = []
        crossplane.resourceRefs = []
        managementPolicies = ["*"]
    }
    status.conditions = [{type = "Ready", status = "True"}, {type = "Synced", status = "True"}]
}
_readyCRDs = [
    {
        apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
        kind = "Object"
        metadata = {
            name = crd.resourceName
            annotations = {"crossplane.io/composition-resource-name" = "crd-" + crd.name}
        }
        status = {
            conditions = [{type = "Ready", status = "True"}, {type = "Synced", status = "True"}]
            atProvider.manifest = {
                metadata.annotations = {
                    "hops.ops.com.ai/lbc-crd-chart-version" = "3.8.0"
                    "hops.ops.com.ai/lbc-crd-target" = "ProviderConfig/test-kubernetes|ProviderConfig/test-cluster"
                }
                status.conditions = [{type = "Established", status = "True"}]
            }
        }
    } for crd in _crds
]
_crdAssertions = [
    {
        apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
        kind = "Object"
        metadata.name = crd.resourceName
        spec = {
            managementPolicies = ["Observe", "Create", "Update"]
            providerConfigRef = {name = "test-kubernetes", kind = "ProviderConfig"}
            forProvider.manifest = {
                apiVersion = "apiextensions.k8s.io/v1"
                kind = "CustomResourceDefinition"
                metadata.name = crd.name
                metadata.annotations = {"hops.ops.com.ai/lbc-crd-target" = "ProviderConfig/test-kubernetes|ProviderConfig/test-cluster"}
            }
        }
    } for crd in _crds
]

_items = [
    # ==========================================================================
    # Test 1: Minimal input renders Helm Release and Pod Identity
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "minimal-renders-helm-and-pod-identity"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "LBCStack"
                metadata.name = "test-alb"
                spec = {
                    clusterName = "test-cluster"
                    aws = {
                        region = "us-east-1"
                    }
                }
            }
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "test-alb"
                    spec.forProvider.chart.version = "3.8.0"
                    spec.forProvider.values = {
                        clusterName = "test-cluster"
                        resources = {
                            requests = {cpu = "15m", memory = "100Mi"}
                            limits = {cpu = "200m", memory = "768Mi"}
                        }
                    }
                }
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "PodIdentity"
                    metadata.name = "test-alb"
                    spec = {
                        clusterName = "test-cluster"
                        region = "us-east-1"
                        serviceAccount = {
                            name = "aws-load-balancer-controller"
                            namespace = "kube-system"
                        }
                    }
                }
            ]
        }
    }

    # ==========================================================================
    # Test 2: Custom labels are applied to both resources
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "custom-labels-applied-to-both"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "LBCStack"
                metadata.name = "labeled-alb"
                spec = {
                    clusterName = "test-cluster"
                    labels = {
                        team = "platform"
                    }
                    aws = {
                        region = "us-east-1"
                    }
                }
            }
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata = {
                        name = "labeled-alb"
                        labels = {
                            "hops.ops.com.ai/managed" = "true"
                            "hops.ops.com.ai/lbcstack" = "labeled-alb"
                            team = "platform"
                        }
                    }
                }
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "PodIdentity"
                    metadata = {
                        name = "labeled-alb"
                        labels = {
                            "hops.ops.com.ai/managed" = "true"
                            "hops.ops.com.ai/lbcstack" = "labeled-alb"
                            team = "platform"
                        }
                    }
                }
            ]
        }
    }

    # ==========================================================================
    # Test 3: AWS rolePrefix propagates to PodIdentity
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "aws-role-prefix-propagates"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "LBCStack"
                metadata.name = "prefixed-alb"
                spec = {
                    clusterName = "prod-cluster"
                    aws = {
                        region = "us-west-2"
                        rolePrefix = "prod-"
                    }
                }
            }
            assertResources = [
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "PodIdentity"
                    metadata.name = "prefixed-alb"
                    spec = {
                        rolePrefix = "prod-"
                        serviceAccount = {
                            namespace = "kube-system"
                        }
                    }
                }
            ]
        }
    }

    # ==========================================================================
    # Test 4: Default namespace is kube-system
    # ==========================================================================
    metav1alpha1.CompositionTest {
        metadata.name = "default-namespace-kube-system"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "LBCStack"
                metadata.name = "ns-test"
                spec = {
                    clusterName = "test-cluster"
                    aws = {
                        region = "us-east-1"
                    }
                }
            }
            assertResources = [
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "ns-test"
                    spec.forProvider.namespace = "kube-system"
                }
            ]
        }
    }
    metav1alpha1.CompositionTest {
        metadata.name = "import-existing-identity"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            xrPath = "examples/lbcstacks/import-identity.yaml"
            timeoutSeconds = 60
            validate = False
            assertResources = [
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "PodIdentity"
                    metadata.name = "existing-controller"
                    spec = {
                        managementPolicies = ["Observe"]
                        roleNameOverride = "example-controller"
                        role.externalName = "example-controller"
                        association.externalName = "a-0123456789abcdef0"
                        inlinePolicy = []
                        managedPolicyArns = []
                    }
                }
                {
                    apiVersion = "helm.m.crossplane.io/v1beta1"
                    kind = "Release"
                    metadata.name = "existing"
                    spec.forProvider.chart.version = "3.5.0"
                }
            ]
        }
    }
    metav1alpha1.CompositionTest {
        metadata.name = "bundled-crds-retain-old-chart-until-established"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = _crdXR
            observedResources = [_oldRelease] + _readyCRDs[:6]
            assertResources = _crdAssertions + [{
                apiVersion = "helm.m.crossplane.io/v1beta1"
                kind = "Release"
                metadata.name = "aws-load-balancer-controller"
                spec.forProvider.chart.version = "3.5.0"
            }]
        }
    }
    metav1alpha1.CompositionTest {
        metadata.name = "bundled-crds-established-select-new-chart"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = _crdXR
            observedResources = [_oldRelease] + _readyCRDs
            assertResources = _crdAssertions + [{
                apiVersion = "helm.m.crossplane.io/v1beta1"
                kind = "Release"
                metadata.name = "aws-load-balancer-controller"
                spec.forProvider.chart.version = "3.8.0"
            }]
        }
    }

    metav1alpha1.CompositionTest {
        metadata.name = "retargeted-crds-do-not-reuse-previous-cluster-readiness"
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "LBCStack"
                metadata.name = "aws-load-balancer-controller"
                spec = {
                    clusterName = "new-cluster"
                    name = "new-controller"
                    namespace = "new-namespace"
                    awsProviderConfigRef = {name = "new-aws", kind = "ProviderConfig"}
                    kubernetesProviderConfigRef = {name = "new-kubernetes", kind = "ProviderConfig"}
                    helmProviderConfigRef = {name = "new-helm", kind = "ProviderConfig"}
                    aws.region = "us-east-1"
                    aws.podIdentity.name = "new-identity"
                }
            }
            observedResources = [_oldRelease, _oldIdentity] + _readyCRDs
            assertResources = [{
                apiVersion = "helm.m.crossplane.io/v1beta1"
                kind = "Release"
                metadata.name = "aws-load-balancer-controller"
                spec = {
                    providerConfigRef = {name = "test-cluster", kind = "ProviderConfig"}
                    forProvider = {
                        chart.version = "3.5.0"
                        namespace = "kube-system"
                        values.clusterName = "test-cluster"
                    }
                }
            }, {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "PodIdentity"
                metadata.name = "aws-load-balancer-controller"
                spec = {
                    clusterName = "test-cluster"
                    providerConfigRef = {name = "old-aws", kind = "ProviderConfig"}
                    serviceAccount = {name = "aws-load-balancer-controller", namespace = "kube-system"}
                    inlinePolicy = []
                }
            }, {
                apiVersion = "protection.crossplane.io/v1beta1"
                kind = "Usage"
                metadata.name = "aws-load-balancer-controller-delete-helm-lbc-before-pod-identity"
                spec = {
                    of.resourceRef.name = "aws-load-balancer-controller"
                    by.resourceRef.name = "aws-load-balancer-controller"
                }
            }, {
                apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                kind = "Object"
                metadata.name = _crds[0].resourceName
                spec = {
                    providerConfigRef = {name = "new-kubernetes", kind = "ProviderConfig"}
                    forProvider.manifest.metadata.annotations = {"hops.ops.com.ai/lbc-crd-target" = "ProviderConfig/new-kubernetes|ProviderConfig/new-helm"}
                }
            }]
        }
    }

]

# All seven Objects exist but one does not satisfy each guard independently.
_gateCases = [
    {name = "stale-version", version = "3.5.0", established = "True", synced = "True", ready = "True"}
    {name = "not-established", version = "3.8.0", established = "False", synced = "True", ready = "True"}
    {name = "not-synced", version = "3.8.0", established = "True", synced = "False", ready = "True"}
    {name = "not-ready", version = "3.8.0", established = "True", synced = "True", ready = "False"}
]

items = _items + [
    metav1alpha1.CompositionTest {
        metadata.name = "bundled-crds-gate-" + case.name
        spec = {
            compositionPath = "apis/lbcstacks/composition.yaml"
            xrdPath = "apis/lbcstacks/definition.yaml"
            timeoutSeconds = 60
            validate = False
            xr = _crdXR
            observedResources = [_oldRelease] + _readyCRDs[:6] + [{
                apiVersion = "kubernetes.m.crossplane.io/v1alpha1"
                kind = "Object"
                metadata = _readyCRDs[6].metadata
                status = {
                    conditions = [{type = "Ready", status = case.ready}, {type = "Synced", status = case.synced}]
                    atProvider.manifest = {
                        metadata.annotations = {
                            "hops.ops.com.ai/lbc-crd-chart-version" = case.version
                            "hops.ops.com.ai/lbc-crd-target" = "ProviderConfig/test-kubernetes|ProviderConfig/test-cluster"
                        }
                        status.conditions = [{type = "Established", status = case.established}]
                    }
                }
            }]
            assertResources = _crdAssertions + [{
                apiVersion = "helm.m.crossplane.io/v1beta1"
                kind = "Release"
                metadata.name = "aws-load-balancer-controller"
                spec.forProvider.chart.version = "3.5.0"
            }]
        }
    } for case in _gateCases
]
