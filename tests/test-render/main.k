import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1
import models.k8s.apimachinery.pkg.apis.meta.v1 as metav1

# ==============================================================================
# Unit tests for aws LBCStack XRD
# ==============================================================================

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
]

items = _items
