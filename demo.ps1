param(
    [string]$Namespace = "projet-final",
    [string]$MonitoringNamespace = "monitoring"
)

# --- Pause interactive : la démo attend une touche avant chaque étape ---
function Wait-Step {
    param([string]$Message = "Appuyer sur une touche pour continuer...")
    Write-Host ""
    Write-Host $Message -ForegroundColor DarkGray
    try {
        $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    } catch {
        Read-Host | Out-Null
    }
    Write-Host ""
}

function Step {
    param([string]$Title)
    Write-Host ""
    Write-Host "=== $Title ===" -ForegroundColor Cyan
}

$jobs = @()

Write-Host "=== Démo Kubernetes - Microservices Shop ===" -ForegroundColor Cyan
Write-Host "Namespaces : $Namespace / $MonitoringNamespace" -ForegroundColor DarkCyan
Wait-Step "Prêt à démarrer..."

# 1) Vue d'ensemble
Step "1/9 - État global du cluster"
kubectl get all -n $Namespace
Write-Host ""
kubectl get all -n $MonitoringNamespace
Wait-Step

# 2) Sécurité : RBAC, NetworkPolicy, non-root
Step "2/9 - Sécurité : ServiceAccounts dédiés, NetworkPolicy, non-root"
Write-Host "-- ServiceAccounts (un par service, pas de 'default')" -ForegroundColor Yellow
kubectl get serviceaccount -n $Namespace
Write-Host ""
Write-Host "-- NetworkPolicy (deny-all + allow explicite par flux)" -ForegroundColor Yellow
kubectl get networkpolicy -n $Namespace
Write-Host ""
Write-Host "-- Conteneurs non-root (exemple catalog-api)" -ForegroundColor Yellow
kubectl get deployment catalog-api -n $Namespace -o jsonpath='{.spec.template.spec.containers[0].securityContext}'
Write-Host ""
Wait-Step

# 3) Application réelle branchée sur PostgreSQL
Step "3/9 - Application (catalogue/commandes lus depuis PostgreSQL)"
$feJob = Start-Job -ScriptBlock { kubectl port-forward -n $using:Namespace svc/frontend 8080:80 }
$jobs += $feJob
Start-Sleep -Seconds 3
Write-Host "-- GET /api/catalog" -ForegroundColor Yellow
Invoke-RestMethod http://localhost:8080/api/catalog | Format-Table
Write-Host "-- GET /api/orders" -ForegroundColor Yellow
Invoke-RestMethod http://localhost:8080/api/orders | Format-Table
Write-Host "Ouverture du navigateur (http://localhost:8080)..." -ForegroundColor Yellow
Start-Process "http://localhost:8080"
Wait-Step

# 4) Ingress
Step "4/9 - Ingress"
kubectl get ingress -n $Namespace
Write-Host ""
Write-Host "Note : l'accès direct par IP Minikube ne fonctionne pas sous Windows avec le driver docker" -ForegroundColor DarkYellow
Write-Host "(limitation connue). L'accès démontré ci-dessus passe par 'kubectl port-forward'." -ForegroundColor DarkYellow
Wait-Step

# 5) Autoscaling
Step "5/9 - Autoscaling (HPA sur les 3 services)"
kubectl get hpa -n $Namespace
Wait-Step

# 6) Résilience : self-healing
Step "6/9 - Résilience : self-healing"
$pod = kubectl get pod -n $Namespace -l app=frontend -o jsonpath='{.items[0].metadata.name}'
Write-Host "Suppression du pod $pod..." -ForegroundColor Yellow
kubectl delete pod -n $Namespace $pod
Start-Sleep -Seconds 5
kubectl get pods -n $Namespace -l app=frontend
Wait-Step

# 7) Rollout et rollback
Step "7/9 - Rollout et rollback"
Write-Host "-- On déploie une image invalide pour simuler un mauvais rollout..." -ForegroundColor Yellow
kubectl set image deployment/frontend frontend=frontend:does-not-exist -n $Namespace
kubectl rollout status deployment/frontend -n $Namespace --timeout=15s
kubectl get pods -n $Namespace -l app=frontend
Wait-Step "Le nouveau pod est en ImagePullBackOff. Appuyer sur une touche pour faire le rollback..."
Write-Host "-- Rollback vers la version précédente..." -ForegroundColor Yellow
kubectl rollout undo deployment/frontend -n $Namespace
kubectl rollout status deployment/frontend -n $Namespace --timeout=60s
kubectl get pods -n $Namespace -l app=frontend
Wait-Step

# 8) Observabilité : Grafana + Prometheus
Step "8/9 - Observabilité : dashboard Grafana + alertes Prometheus"
$grafJob = Start-Job -ScriptBlock { kubectl port-forward -n $using:MonitoringNamespace svc/grafana 3000:3000 }
$promJob = Start-Job -ScriptBlock { kubectl port-forward -n $using:MonitoringNamespace svc/prometheus 9090:9090 }
$jobs += $grafJob
$jobs += $promJob
Start-Sleep -Seconds 3
Write-Host "Ouverture de Grafana (admin/admin) et Prometheus..." -ForegroundColor Yellow
Start-Process "http://localhost:3000/d/shop-overview"
Start-Process "http://localhost:9090/alerts"
Wait-Step

# 9) Logs structurés
Step "9/9 - Logs structurés (JSON)"
kubectl logs deployment/catalog-api -n $Namespace --tail=10
Wait-Step "Fin de la démo. Appuyer sur une touche pour nettoyer les port-forwards..."

# Nettoyage des port-forwards en arrière-plan
Write-Host "Nettoyage des port-forwards..." -ForegroundColor DarkGray
$jobs | Stop-Job -ErrorAction SilentlyContinue
$jobs | Remove-Job -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "=== Démo terminée ===" -ForegroundColor Cyan
