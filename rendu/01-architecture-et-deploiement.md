# Architecture et déploiement — Microservices Shop sur Kubernetes

Projet final "Clusteurisation de conteneurs" — déploiement d'une application microservices sur Kubernetes avec CI/CD, observabilité et haute disponibilité.

## 1. Contexte et objectif

L'application est un petit e-commerce de démonstration composé d'un frontend, deux APIs backend et une base de données, déployé sur un cluster Kubernetes (Minikube en local) avec les pratiques attendues d'une équipe "platform" : déploiement reproductible, scalabilité, résilience, CI/CD, observabilité et sécurité.

## 2. Architecture

```mermaid
flowchart TB
    User["Navigateur"] -->|"Host: microservices.local"| Ingress["Ingress Controller (nginx)"]
    Ingress --> SvcFrontend["Service frontend :80"]
    SvcFrontend --> PodFrontend["Pod frontend — Nginx :8080"]
    PodFrontend -->|"proxy /api/catalog"| SvcCatalog["Service catalog-api :3000"]
    PodFrontend -->|"proxy /api/orders"| SvcOrders["Service orders-api :3001"]
    SvcCatalog --> PodCatalog["Pod catalog-api — Node.js"]
    SvcOrders --> PodOrders["Pod orders-api — Node.js"]
    PodCatalog --> SvcPg["Service postgres :5432"]
    PodOrders --> SvcPg
    SvcPg --> Pg[("StatefulSet postgres + PVC")]

    subgraph mon["Namespace monitoring"]
        KSM["kube-state-metrics"] --> Prom["Prometheus"]
        Prom --> Graf["Grafana"]
    end

    PodFrontend -.metrics.-> KSM
    PodCatalog -.metrics.-> KSM
    PodOrders -.metrics.-> KSM
```

### Composants (namespace `projet-final`)

| Composant | Type K8s | Rôle |
|---|---|---|
| `frontend` | Deployment (1→3, HPA) | Nginx : sert le HTML statique + reverse-proxy vers les 2 APIs |
| `catalog-api` | Deployment (1→3, HPA) | API Node.js — lit la table `products` en PostgreSQL |
| `orders-api` | Deployment (1→3, HPA) | API Node.js — lit la table `orders` en PostgreSQL |
| `postgres` | StatefulSet + PVC (1Gi) | Base de données, schéma et données de seed auto-provisionnés au premier démarrage |

Le monitoring (`kube-state-metrics`, `prometheus`, `grafana`) vit dans un namespace séparé `monitoring`.

### Flux réseau

Le routage HTTP applicatif (`/api/catalog`, `/api/orders`) est fait par Nginx à l'intérieur du pod `frontend`, pas par l'Ingress — celui-ci ne route que vers le Service `frontend` (host `microservices.local`). Chaque service backend n'est joignable que par Service K8s (jamais par IP de pod, éphémère).

## 3. Prérequis

- Docker (+ Docker Desktop sous Windows)
- Minikube
- kubectl

## 4. Commandes de déploiement

```bash
# Démarrage du cluster
minikube start --driver=docker --cpus=2 --memory=4096 --addons=ingress,metrics-server

# Build des images dans le daemon Docker de Minikube
minikube -p minikube docker-env | Invoke-Expression   # PowerShell
docker build -t catalog-api:latest app/catalog-api
docker build -t orders-api:latest app/orders-api
docker build -t frontend:latest app/frontend

# Secret local (non versionné, cf. .gitignore)
cp k8s/secret.yaml.example k8s/secret.yaml

# Déploiement
kubectl apply -f k8s/
```

`setup-local.ps1` automatise l'ensemble de cette séquence. Vérification :

```bash
kubectl get all -n projet-final
kubectl get ingress -n projet-final
```

## 5. Choix techniques

- **Deployment vs StatefulSet** : les 3 services applicatifs sont stateless (Deployment, RollingUpdate par défaut) ; PostgreSQL est un StatefulSet avec PVC pour garder une identité et un stockage stables entre redémarrages.
- **ConfigMap + Secret** : `app-config` porte les valeurs non sensibles (host/port/nom de la base), `app-secret` le mot de passe. Consommés à la fois par les APIs (`envFrom`) et par PostgreSQL lui-même (`configMapKeyRef`/`secretKeyRef`), une seule source de vérité pour les identifiants DB.
- **Sécurité** :
  - `default-deny-ingress` + 4 `NetworkPolicy` `allow-*` ciblées (modèle zero-trust : ingress→frontend, frontend→APIs, APIs→postgres).
  - Chaque service a son propre `ServiceAccount` dédié (`automountServiceAccountToken: false`), pas de ServiceAccount `default` implicite.
  - Conteneurs non-root (`runAsNonRoot`, `runAsUser` numérique, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]`) sur `frontend`/`catalog-api`/`orders-api` ; `catalog-api`/`orders-api` ajoutent `readOnlyRootFilesystem: true`.
  - Scan d'image Trivy (HIGH/CRITICAL, bloquant) dans la CI.
  - `k8s/secret.yaml` n'est pas versionné dans Git (template `secret.yaml.example` fourni ; en CI, le Secret est généré à la volée depuis un secret GitHub Actions).
- **Scalabilité** : HorizontalPodAutoscaler (CPU 50%, 1→3 replicas) sur les 3 services applicatifs, appuyé sur `metrics-server` et des `resources.requests` définies partout.
- **CI/CD** (GitHub Actions) : build des 3 images → scan Trivy → push vers GHCR (tag par commit SHA) → déploiement (`kubectl apply`) avec réécriture de l'image cible dans les manifests.
- **Observabilité** : `kube-state-metrics` expose l'état des objets K8s (replicas, restarts, HPA) en métriques Prometheus ; Prometheus évalue des règles d'alerte réelles (`TargetDown`, `PodCrashLooping`, `DeploymentReplicasUnavailable`) ; Grafana affiche un dashboard provisionné automatiquement depuis le dépôt (pas créé à la main dans l'UI). Logs applicatifs structurés en JSON (`catalog-api`/`orders-api`).

## 6. Limites connues (assumées)

- **NetworkPolicy non appliquée par le CNI par défaut de Minikube** : les règles sont correctes et se comporteraient normalement sur un cluster avec Calico/Cilium (ou la plupart des clusters managés), mais Minikube démarré sans `--cni=calico` n'a pas de moteur d'enforcement — vérifié en conditions réelles (`nc` depuis un pod non autorisé aboutit alors qu'il devrait être bloqué).
- **Pas d'Alertmanager** : les règles d'alerte Prometheus s'évaluent et passent bien "firing", mais aucune notification (email/Slack) n'est réellement envoyée.
- **Accès Ingress direct par IP Minikube indisponible sous Windows** (driver Docker) : contournement via `kubectl port-forward` ou `minikube service`, qui restent fonctionnellement corrects (voir [03-demo-live.md](03-demo-live.md)).
- **Postgres partiellement durci côté PodSecurity** (`allowPrivilegeEscalation: false` seulement) : l'image officielle a besoin de démarrer root pour initialiser le volume de données au premier lancement.
