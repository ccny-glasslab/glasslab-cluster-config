# metrics-server

Cluster-wide resource metrics for `kubectl top` and HPA.

This is the upstream `metrics-server` v0.9.1 manifest, pinned to the amd64
image digest. It runs in `kube-system` and registers
`v1beta1.metrics.k8s.io`.

`--kubelet-insecure-tls` is set because kubeadm's kubelet serving certificates
are self-signed in this cluster. The metrics-server still authenticates to the
kubelet with its service-account token; only the kubelet certificate chain is
not verified.

## Apply

```bash
kubectl apply -f kubeadm/cluster-addons/metrics-server/00-components.yaml
kubectl -n kube-system rollout status deploy/metrics-server
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
```

If `kubectl top` reports `ServiceUnavailable`, check
`kubectl -n kube-system logs deploy/metrics-server` first.
