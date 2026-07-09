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

# Résout minikube.exe même s'il n'est pas sur le PATH (ex: installé manuellement dans %USERPROFILE%\bin)
function Resolve-Minikube {
    $cmd = Get-Command minikube -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $fallback = Join-Path $env:USERPROFILE "bin\minikube.exe"
    if (Test-Path $fallback) { return $fallback }
    return "minikube"
}
$minikubeExe = Resolve-Minikube

$jobs = @()

Write-Host "=== Démo Kubernetes - Microservices Shop ===" -ForegroundColor Cyan
Write-Host "Namespaces : $Namespace / $MonitoringNamespace" -ForegroundColor DarkCyan
Wait-Step "Prêt à démarrer..."

# 1) Vue d'ensemble
Step "1/10 - État global du cluster (kubectl get all)"
kubectl get all -n $Namespace
Write-Host ""
kubectl get all -n $MonitoringNamespace
Wait-Step

# 2) Sécurité : RBAC, NetworkPolicy, non-root
Step "2/10 - Sécurité : ServiceAccounts dédiés, NetworkPolicy, non-root"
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
Step "3/10 - Application (catalogue/commandes lus depuis PostgreSQL)"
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

# 4) Ingress : accès réel via le controller (pas juste le Service)
Step "4/10 - Ingress : afficher la ressource et y accéder réellement"
kubectl get ingress -n $Namespace -o wide
Write-Host ""
Write-Host "Tunnel vers le controller Ingress (minikube service - nécessaire sous Windows/driver docker" -ForegroundColor Yellow
Write-Host "car l'IP du node minikube n'est pas routable directement depuis Windows)..." -ForegroundColor Yellow
$ingJob = Start-Job -ScriptBlock { & $using:minikubeExe service ingress-nginx-controller -n ingress-nginx --url }
$jobs += $ingJob
Start-Sleep -Seconds 6
$ingOutput = (Receive-Job -Job $ingJob -Keep -ErrorAction SilentlyContinue | Where-Object { $_ -is [string] }) -join "`n"
$ingUrl = [regex]::Match($ingOutput, 'http://127\.0\.0\.1:\d+').Value
if ($ingUrl) {
    Write-Host "Requête à travers l'Ingress réel (Host: microservices.local) sur $ingUrl" -ForegroundColor Yellow
    Invoke-RestMethod -Uri "$ingUrl/api/catalog" -Headers @{ Host = "microservices.local" } | Format-Table
} else {
    Write-Host "Tunnel pas encore prêt, relancer 'minikube service ingress-nginx-controller -n ingress-nginx --url' manuellement si besoin." -ForegroundColor Red
}
Wait-Step

# 5) Autoscaling : état de repos
Step "5/10 - Autoscaling : HPA au repos (les 3 services)"
kubectl get hpa -n $Namespace
Wait-Step

# 6) Autoscaling : montée en charge réelle et scale-up
Step "6/10 - Autoscaling : montée en charge et scale-up du HPA"
Write-Host "Lancement d'un générateur de charge contre catalog-api (20 boucles parallèles)..." -ForegroundColor Yellow
kubectl run load-generator --image=busybox:1.28 --restart=Never -n $Namespace -- /bin/sh -c 'for i in $(seq 1 20); do (while true; do wget -q -O- http://catalog-api:3000/api/catalog > /dev/null 2>&1; done) & done; sleep 300'
Write-Host "Suivi du HPA (jusqu'à ~2-3 minutes pour dépasser le seuil de 50% CPU)..." -ForegroundColor Yellow
$maxWait = 180
$elapsed = 0
while ($elapsed -lt $maxWait) {
    kubectl get hpa catalog-api-hpa -n $Namespace
    $current = kubectl get hpa catalog-api-hpa -n $Namespace -o jsonpath='{.status.currentReplicas}'
    if ($current -ne "1") {
        Write-Host "Scale-up détecté : catalog-api a $current replicas !" -ForegroundColor Green
        break
    }
    Start-Sleep -Seconds 10
    $elapsed += 10
}
kubectl get pods -n $Namespace -l app=catalog-api
Write-Host ""
Write-Host "Nettoyage du générateur de charge..." -ForegroundColor Yellow
kubectl delete pod load-generator -n $Namespace --force --grace-period=0 2>$null
Write-Host "Le HPA redescendra automatiquement à 1 replica après quelques minutes de stabilisation (non attendu ici)." -ForegroundColor DarkYellow
Wait-Step

# 7) Résilience : self-healing
Step "7/10 - Résilience : self-healing"
$pod = kubectl get pod -n $Namespace -l app=frontend -o jsonpath='{.items[0].metadata.name}'
Write-Host "Suppression du pod $pod..." -ForegroundColor Yellow
kubectl delete pod -n $Namespace $pod
Start-Sleep -Seconds 5
kubectl get pods -n $Namespace -l app=frontend
Wait-Step

# 8) Rollout et rollback
Step "8/10 - Rollout et rollback"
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

# 9) Observabilité : Grafana + Prometheus
Step "9/10 - Observabilité : dashboard Grafana + alertes Prometheus"
$grafJob = Start-Job -ScriptBlock { kubectl port-forward -n $using:MonitoringNamespace svc/grafana 3000:3000 }
$promJob = Start-Job -ScriptBlock { kubectl port-forward -n $using:MonitoringNamespace svc/prometheus 9090:9090 }
$jobs += $grafJob
$jobs += $promJob
Start-Sleep -Seconds 3
Write-Host "Ouverture de Grafana (admin/admin) et Prometheus..." -ForegroundColor Yellow
Start-Process "http://localhost:3000/d/shop-overview"
Start-Process "http://localhost:9090/alerts"
Wait-Step

# 10) Logs structurés
Step "10/10 - Logs structurés (JSON)"
kubectl logs deployment/catalog-api -n $Namespace --tail=10
Wait-Step "Fin de la démo. Appuyer sur une touche pour nettoyer les port-forwards..."

# Nettoyage des port-forwards en arrière-plan
Write-Host "Nettoyage des port-forwards..." -ForegroundColor DarkGray
$jobs | Stop-Job -ErrorAction SilentlyContinue
$jobs | Remove-Job -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "=== Démo terminée ===" -ForegroundColor Cyan
