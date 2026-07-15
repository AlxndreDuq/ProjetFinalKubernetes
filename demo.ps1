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

# Petite ligne explicative affichée juste avant un bloc "NAME" de kubectl get
function Explain {
    param([string]$Text)
    Write-Host $Text -ForegroundColor DarkGray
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

Write-Host "--- Namespace applicatif : $Namespace ---" -ForegroundColor Magenta

Explain "Pods : l'unité d'exécution de base de Kubernetes. Chaque pod fait tourner un ou plusieurs conteneurs (ici les 3 microservices + PostgreSQL)."
kubectl get pods -n $Namespace
Write-Host ""

Explain "Services : point d'entrée réseau stable (IP/DNS interne) pour joindre les pods, qui changent d'IP à chaque redémarrage."
kubectl get services -n $Namespace
Write-Host ""

Explain "Deployments : pilotent le nombre de réplicas et gèrent les mises à jour/rollbacks de chaque microservice (applications sans état)."
kubectl get deployments -n $Namespace
Write-Host ""

Explain "ReplicaSets : générés automatiquement par chaque Deployment ; ils garantissent que le nombre de pods demandé tourne réellement."
kubectl get replicasets -n $Namespace
Write-Host ""

Explain "StatefulSet : comme un Deployment, mais pour une application avec état (ici PostgreSQL) : identité stable et stockage persistant attaché."
kubectl get statefulsets -n $Namespace
Write-Host ""

Explain "HorizontalPodAutoscaler (HPA) : ajuste automatiquement le nombre de réplicas en fonction de la charge CPU/mémoire observée."
kubectl get hpa -n $Namespace
Write-Host ""

Write-Host "--- Namespace monitoring : $MonitoringNamespace ---" -ForegroundColor Magenta

Explain "Pods : la stack d'observabilité (Grafana, Prometheus, kube-state-metrics)."
kubectl get pods -n $MonitoringNamespace
Write-Host ""

Explain "Services : exposent Grafana, Prometheus et kube-state-metrics à l'intérieur du cluster."
kubectl get services -n $MonitoringNamespace
Write-Host ""

Explain "Deployments : gèrent les réplicas de chaque composant de monitoring."
kubectl get deployments -n $MonitoringNamespace
Write-Host ""

Explain "ReplicaSets : générés par les Deployments ci-dessus pour garantir le nombre de pods en fonctionnement."
kubectl get replicasets -n $MonitoringNamespace
Write-Host ""

Wait-Step

# 2) Sécurité : RBAC, NetworkPolicy, non-root
Step "2/10 - Sécurité : ServiceAccounts dédiés, NetworkPolicy, non-root"

Write-Host "-- ServiceAccounts (un par service, pas de 'default')" -ForegroundColor Yellow
Explain "Un ServiceAccount est l'identité qu'un pod utilise pour s'authentifier auprès de l'API Kubernetes. Un ServiceAccount dédié par service (plutôt que le 'default' partagé) permet de limiter précisément, via RBAC, ce que chaque microservice a le droit de faire."
kubectl get serviceaccount -n $Namespace
Write-Host ""

Write-Host "-- NetworkPolicy (deny-all + allow explicite par flux)" -ForegroundColor Yellow
Explain "Une NetworkPolicy filtre le trafic réseau entre pods, comme un pare-feu interne au cluster. Ici tout est bloqué par défaut (deny-all), puis chaque flux légitime (ingress->frontend, frontend->API, API->postgres) est autorisé explicitement : c'est le principe du moindre privilège."
kubectl get networkpolicy -n $Namespace
Write-Host ""

Write-Host "-- Conteneurs non-root (exemple catalog-api)" -ForegroundColor Yellow
Explain "Le securityContext définit les contraintes d'exécution du conteneur : ici, pas d'escalade de privilèges, toutes les capabilities Linux retirées, système de fichiers racine en lecture seule et exécution avec un utilisateur non-root (UID 1000). Cela réduit fortement ce qu'un attaquant pourrait faire en cas de compromission du conteneur."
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
Write-Host "Génération de quelques requêtes variées (succès, méthode différente, 404) pour des logs plus parlants..." -ForegroundColor Yellow
# On cible un pod précis (et non le Service ou "deployment/catalog-api") pour être sûr
# que le trafic généré et la lecture des logs pointent tous les deux vers le même pod
# (avec l'autoscaling, il peut y avoir plusieurs replicas en parallèle).
$logPod = kubectl get pod -n $Namespace -l app=catalog-api -o jsonpath='{.items[0].metadata.name}'
$logJob = Start-Job -ScriptBlock { kubectl port-forward -n $using:Namespace "pod/$using:logPod" 3010:3000 }
$jobs += $logJob
Start-Sleep -Seconds 3
# Invoke-RestMethod lève une exception sur les statuts 4xx/5xx (même avec -ErrorAction) :
# on l'avale ici, seule la trace côté serveur nous intéresse.
foreach ($call in @(
    @{ Uri = "http://localhost:3010/api/catalog" },
    @{ Uri = "http://localhost:3010/api/catalog" },
    @{ Uri = "http://localhost:3010/api/catalog"; Method = "Post" },
    @{ Uri = "http://localhost:3010/api/catalog/999" },
    @{ Uri = "http://localhost:3010/produit-inconnu" }
)) {
    try { Invoke-RestMethod @call | Out-Null } catch {}
}
Start-Sleep -Seconds 1
Write-Host "-- Logs applicatifs (sondes /healthz de Kubernetes filtrées) --" -ForegroundColor Yellow
# On matérialise le résultat dans une variable avant de l'afficher : sinon, le rendu du
# pipeline (Select-Object -Last doit bufferiser tout le flux) peut n'apparaître à l'écran
# qu'au moment du ReadKey bloquant de Wait-Step, bien après les messages qui suivent.
$logLines = kubectl logs "pod/$logPod" -n $Namespace --tail=200 | Select-String -Pattern '"url":"/healthz"' -NotMatch | Select-Object -Last 12
foreach ($line in $logLines) { Write-Host $line.Line }
Wait-Step "Fin de la démo. Appuyer sur une touche pour nettoyer les port-forwards..."

# Nettoyage des port-forwards en arrière-plan
Write-Host "Nettoyage des port-forwards..." -ForegroundColor DarkGray
$jobs | Stop-Job -ErrorAction SilentlyContinue
$jobs | Remove-Job -ErrorAction SilentlyContinue

# Stop-Job n'arrête pas toujours le processus kubectl.exe sous-jacent (les jobs natifs
# sous Windows peuvent survivre à leur job PowerShell) : on tue explicitement par PID
# les kubectl port-forward restants liés à cette démo, pour éviter d'en accumuler d'un
# lancement à l'autre.
try {
    Get-CimInstance Win32_Process -Filter "Name='kubectl.exe'" -ErrorAction Stop |
        Where-Object { $_.CommandLine -match 'port-forward' -and ($_.CommandLine -match [regex]::Escape($Namespace) -or $_.CommandLine -match [regex]::Escape($MonitoringNamespace)) } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
} catch {}

Write-Host ""
Write-Host "=== Démo terminée ===" -ForegroundColor Cyan
