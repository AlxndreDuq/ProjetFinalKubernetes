param(
    [string]$Namespace = "projet-final"
)

# Resout minikube.exe meme s'il n'est pas sur le PATH (ex: installe manuellement dans %USERPROFILE%\bin)
function Resolve-Minikube {
    $cmd = Get-Command minikube -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $fallback = Join-Path $env:USERPROFILE "bin\minikube.exe"
    if (Test-Path $fallback) { return $fallback }
    return "minikube"
}
$minikubeExe = Resolve-Minikube

Write-Host "=== Setup local - Microservices Shop sur Minikube ===" -ForegroundColor Cyan
Write-Host ""

Write-Host "1/6 - Demarrage de Minikube" -ForegroundColor Yellow
& $minikubeExe start --driver=docker --cpus=2 --memory=4096 --addons=ingress,metrics-server
Write-Host ""

Write-Host "2/6 - Redirection du CLI docker vers le daemon de Minikube" -ForegroundColor Yellow
& $minikubeExe -p minikube docker-env --shell powershell | Invoke-Expression
Write-Host ""

Write-Host "3/6 - Build des images (dans le daemon Docker de Minikube)" -ForegroundColor Yellow
docker build -t catalog-api:latest app/catalog-api
docker build -t orders-api:latest app/orders-api
docker build -t frontend:latest app/frontend
Write-Host ""

Write-Host "4/6 - Creation du Secret local (non versionne, cf. .gitignore)" -ForegroundColor Yellow
if (-not (Test-Path k8s/secret.yaml)) {
    Copy-Item k8s/secret.yaml.example k8s/secret.yaml
}
Write-Host ""

Write-Host "5/6 - Application des manifests Kubernetes" -ForegroundColor Yellow
kubectl apply -f k8s/
Write-Host ""

Write-Host "6/6 - Attente que les pods demarrent" -ForegroundColor Yellow
Start-Sleep -Seconds 20
Write-Host ""

Write-Host "=== Deploiement termine ===" -ForegroundColor Cyan
kubectl get pods -n $Namespace
kubectl get pods -n monitoring
kubectl get hpa -n $Namespace
Write-Host ""

Write-Host "Pour acceder a l'app :   kubectl port-forward -n $Namespace svc/frontend 8080:80" -ForegroundColor Green
Write-Host "Pour acceder a Grafana : kubectl port-forward -n monitoring svc/grafana 3000:3000  (admin/admin)" -ForegroundColor Green
Write-Host "Pour acceder a Prometheus : kubectl port-forward -n monitoring svc/prometheus 9090:9090" -ForegroundColor Green
