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

# Ajoute/maj l'entree IP minikube -> hostname dans C:\Windows\System32\drivers\etc\hosts
function Update-HostsFile {
    param(
        [string]$HostName = "microservices.local",
        [Parameter(Mandatory = $true)][string]$IpAddress
    )
    $hostsPath = "$env:WINDIR\System32\drivers\etc\hosts"
    $pattern = "^\s*\d{1,3}(\.\d{1,3}){3}\s+$([regex]::Escape($HostName))\s*$"
    $hostsContent = Get-Content $hostsPath
    $existingLine = $hostsContent | Where-Object { $_ -match $pattern }

    if ($existingLine -match "^\s*$([regex]::Escape($IpAddress))\s+") {
        Write-Host "Entree hosts deja a jour : $IpAddress $HostName" -ForegroundColor Green
        return
    }

    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Write-Host "Droits administrateur requis pour modifier $hostsPath." -ForegroundColor Red
        Write-Host "Relancez ce script depuis un terminal administrateur, ou ajoutez cette ligne manuellement :" -ForegroundColor Red
        Write-Host "$IpAddress`t$HostName"
        return
    }

    $newContent = $hostsContent | Where-Object { $_ -notmatch $pattern }
    $newContent += "$IpAddress`t$HostName"
    Set-Content -Path $hostsPath -Value $newContent -Encoding ASCII
    Write-Host "Entree hosts mise a jour : $IpAddress $HostName" -ForegroundColor Green
}

Write-Host "=== Setup local - Microservices Shop sur Minikube ===" -ForegroundColor Cyan
Write-Host ""

Write-Host "1/7 - Demarrage de Minikube" -ForegroundColor Yellow
& $minikubeExe start --driver=docker --cpus=2 --memory=4096 --addons=ingress,metrics-server
$minikubeIp = (& $minikubeExe ip).Trim()
Write-Host ""

Write-Host "2/7 - Configuration du fichier hosts (microservices.local -> $minikubeIp)" -ForegroundColor Yellow
Update-HostsFile -IpAddress $minikubeIp
Write-Host ""

Write-Host "3/7 - Redirection du CLI docker vers le daemon de Minikube" -ForegroundColor Yellow
& $minikubeExe -p minikube docker-env --shell powershell | Invoke-Expression
Write-Host ""

Write-Host "4/7 - Build des images (dans le daemon Docker de Minikube)" -ForegroundColor Yellow
docker build -t catalog-api:latest app/catalog-api
docker build -t orders-api:latest app/orders-api
docker build -t frontend:latest app/frontend
Write-Host ""

Write-Host "5/7 - Creation du Secret local (non versionne, cf. .gitignore)" -ForegroundColor Yellow
if (-not (Test-Path k8s/secret.yaml)) {
    Copy-Item k8s/secret.yaml.example k8s/secret.yaml
}
Write-Host ""

Write-Host "6/7 - Application des manifests Kubernetes" -ForegroundColor Yellow
kubectl apply -f k8s/
Write-Host ""

Write-Host "7/7 - Attente que les pods demarrent" -ForegroundColor Yellow
Start-Sleep -Seconds 20
Write-Host ""

Write-Host "=== Deploiement termine ===" -ForegroundColor Cyan
kubectl get pods -n $Namespace
kubectl get pods -n monitoring
kubectl get hpa -n $Namespace
Write-Host ""

Write-Host "Pour acceder a l'app :   http://microservices.local  (si ca ne repond pas, lancez 'minikube tunnel' dans un terminal admin separe, ou utilisez le fallback : kubectl port-forward -n $Namespace svc/frontend 8080:80)" -ForegroundColor Green
Write-Host "Pour acceder a Grafana : kubectl port-forward -n monitoring svc/grafana 3000:3000  (admin/admin)" -ForegroundColor Green
Write-Host "Pour acceder a Prometheus : kubectl port-forward -n monitoring svc/prometheus 9090:9090" -ForegroundColor Green
