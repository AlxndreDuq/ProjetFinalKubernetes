param(
    [string]$Namespace = "projet-final"
)

Write-Host "=== Démo Kubernetes - Microservices Shop ===" -ForegroundColor Cyan
Write-Host ""

Write-Host "1/5 - État global du cluster" -ForegroundColor Yellow
kubectl get all -n $Namespace
Write-Host ""

Write-Host "2/5 - Ingress et accès" -ForegroundColor Yellow
kubectl get ingress -n $Namespace
Write-Host ""

Write-Host "3/5 - Autoscaling" -ForegroundColor Yellow
kubectl get hpa -n $Namespace
Write-Host ""

Write-Host "4/5 - Self-healing" -ForegroundColor Yellow
$pod = kubectl get pod -n $Namespace -l app=frontend -o jsonpath='{.items[0].metadata.name}'
kubectl delete pod -n $Namespace $pod
Start-Sleep -Seconds 5
kubectl get pods -n $Namespace
Write-Host ""

Write-Host "5/5 - Logs" -ForegroundColor Yellow
kubectl logs deployment/frontend -n $Namespace --tail=20
