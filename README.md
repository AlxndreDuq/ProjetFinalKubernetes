# Microservices Shop — Projet final Kubernetes

[![CI/CD](https://github.com/AlxndreDuq/ProjetFinalKubernetes/actions/workflows/ci-cd.yml/badge.svg)](https://github.com/AlxndreDuq/ProjetFinalKubernetes/actions/workflows/ci-cd.yml)
![Kubernetes](https://img.shields.io/badge/Kubernetes-Minikube-326CE5?logo=kubernetes&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-API-339933?logo=node.js&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-images-2496ED?logo=docker&logoColor=white)

Projet final du module **« Clusteurisation de conteneurs »** : concevoir, déployer et opérer une application e-commerce de démonstration, découpée en microservices, sur un cluster Kubernetes — avec CI/CD, scalabilité, résilience, sécurité et observabilité.

## Sommaire

- [Aperçu](#aperçu)
- [Architecture](#architecture)
- [Stack technique](#stack-technique)
- [Structure du dépôt](#structure-du-dépôt)
- [Démarrage rapide](#démarrage-rapide)
- [Accès à l'application](#accès-à-lapplication)
- [Scalabilité, résilience, sécurité](#scalabilité-résilience-sécurité)
- [CI/CD](#cicd)
- [Observabilité](#observabilité)
- [Démo live](#démo-live)
- [Documentation complète](#documentation-complète)
- [Limites connues](#limites-connues)
- [Équipe](#équipe)

## Aperçu

L'application est un petit e-commerce de démonstration : un frontend consulte, via deux API indépendantes, un catalogue de produits et une liste de commandes, toutes deux stockées dans une base PostgreSQL partagée. L'enjeu du projet n'est pas la richesse fonctionnelle de l'application, mais la plateforme d'exécution qui l'entoure. Le projet démontre :

- un déploiement Kubernetes **reproductible** (namespace dédié, manifests versionnés, script de setup en une commande) ;
- la **scalabilité horizontale** (HorizontalPodAutoscaler sur les 3 services applicatifs) ;
- la **résilience** (self-healing via probes de liveness/readiness) ;
- une **sécurité** en profondeur (NetworkPolicy zero-trust, RBAC par ServiceAccount dédié, conteneurs non-root, scan d'images bloquant) ;
- un **pipeline CI/CD** (build, scan de vulnérabilités, push vers un registre d'images) ;
- une **observabilité** complète (métriques Prometheus, dashboard Grafana provisionné, règles d'alerte, logs structurés).

## Architecture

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

Le routage HTTP applicatif (`/api/catalog`, `/api/orders`) est fait par Nginx **à l'intérieur du pod frontend**, pas par l'Ingress — celui-ci ne route que vers le Service `frontend`. Chaque service backend n'est joignable que via son Service Kubernetes, jamais par IP de pod.

| Composant | Type K8s | Rôle |
|---|---|---|
| `frontend` | Deployment (1→3, HPA) | Nginx : sert le HTML statique + reverse-proxy vers les 2 API |
| `catalog-api` | Deployment (1→3, HPA) | API Node.js — lit la table `products` en PostgreSQL |
| `orders-api` | Deployment (1→3, HPA) | API Node.js — lit la table `orders` en PostgreSQL |
| `postgres` | StatefulSet + PVC (1Gi) | Base de données ; schéma et données de seed auto-provisionnés au premier démarrage |
| `kube-state-metrics`, `prometheus`, `grafana` | Deployments (namespace `monitoring`) | Métriques, alerting, dashboard |

Le détail complet (choix techniques, diagrammes de séquence, RBAC, NetworkPolicy…) est dans la [documentation d'architecture](rendu/documentation-complete/documentation-architecture.pdf).

## Stack technique

| Couche | Technologie |
|---|---|
| Orchestration | Kubernetes (Minikube local, driver Docker) |
| Frontend | Nginx (HTML statique + reverse-proxy) |
| API | Node.js (module `http` natif + `pg`) |
| Base de données | PostgreSQL 16 |
| Monitoring | Prometheus, Grafana, kube-state-metrics |
| CI/CD | GitHub Actions, Trivy, kubeconform, GitHub Container Registry (GHCR) |

## Structure du dépôt

```
.
├── app/                        Code source des 3 services
│   ├── frontend/                Nginx (HTML statique + reverse-proxy)
│   ├── catalog-api/              API Node.js — catalogue
│   └── orders-api/                API Node.js — commandes
├── k8s/                          Manifests Kubernetes (namespaces, Deployments,
│                                   StatefulSet, Services, Ingress, HPA, ConfigMap/Secret,
│                                   NetworkPolicy, RBAC, stack de monitoring)
├── .github/workflows/ci-cd.yml  Pipeline CI/CD
├── rendu/                        Livrables remis pour évaluation (voir rendu/README.md)
│   └── documentation-complete/  Documentation d'architecture et d'exploitation (PDF)
├── setup-local.ps1              Déploiement local complet en une commande
├── demo.ps1                      Script de démo interactif pour la soutenance
├── RUNBOOK.md                    Pense-bête de commandes d'exploitation courantes
└── Project.md                    Sujet du projet
```

## Démarrage rapide

Prérequis : Docker, Minikube, kubectl.

```bash
# 1. Démarrage du cluster (addons ingress + metrics-server nécessaires)
minikube start --driver=docker --cpus=2 --memory=4096 --addons=ingress,metrics-server

# 2. Build des images dans le daemon Docker de Minikube
minikube -p minikube docker-env | Invoke-Expression   # PowerShell
docker build -t catalog-api:latest app/catalog-api
docker build -t orders-api:latest app/orders-api
docker build -t frontend:latest app/frontend

# 3. Secret local (non versionné, cf. .gitignore)
cp k8s/secret.yaml.example k8s/secret.yaml
# éditer k8s/secret.yaml pour y mettre un vrai mot de passe si besoin

# 4. Déploiement
kubectl apply -f k8s/
```

`setup-local.ps1` automatise l'ensemble de cette séquence, y compris l'ajout de l'entrée `microservices.local` dans le fichier hosts Windows (IP minikube). Cette étape nécessite des droits administrateur : lancez PowerShell **en tant qu'administrateur** avant d'exécuter le script (sinon le déploiement continue, mais l'entrée hosts doit être ajoutée manuellement).

**Vérification :**

```bash
kubectl get pods -n projet-final
kubectl get pods -n monitoring
kubectl get hpa -n projet-final
```

Un état sain affiche 4 pods `Running` dans `projet-final` (frontend, catalog-api, orders-api, postgres-0) et 3 pods `Running` dans `monitoring`.

## Accès à l'application

```bash
# Accès direct (contourne l'Ingress)
kubectl port-forward -n projet-final svc/frontend 8080:80

# Accès réel via l'Ingress (nécessaire sous Windows, driver Docker,
# où l'IP du node Minikube n'est pas routable directement depuis l'hôte)
minikube service ingress-nginx-controller -n ingress-nginx --url
# puis requêter avec le header Host: microservices.local
```

## Scalabilité, résilience, sécurité

- **HPA** (CPU 50 %, 1 → 3 réplicas) sur `frontend`, `catalog-api` et `orders-api`.
- **Self-healing** via les probes de liveness/readiness sur les 4 services applicatifs.
- **NetworkPolicy zero-trust** : `default-deny-ingress` + 4 règles `allow-*` ciblées entre chaque paire de composants légitime.
- **RBAC** : un `ServiceAccount` dédié par service, `automountServiceAccountToken: false` partout sauf pour `prometheus`/`kube-state-metrics`, qui en ont réellement besoin.
- **Conteneurs durcis** : `runAsNonRoot`, utilisateur numérique, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]` ; `readOnlyRootFilesystem: true` sur les deux API.
- **Secrets** : jamais versionnés en clair (`k8s/secret.yaml` gitignoré, template `secret.yaml.example` fourni).

## CI/CD

Le pipeline (`.github/workflows/ci-cd.yml`) se déclenche à chaque push sur `main` :

1. Build des 3 images Docker.
2. Scan de vulnérabilités Trivy (sévérités `HIGH`/`CRITICAL`, **bloquant**) sur chaque image.
3. Push vers GHCR (`ghcr.io/<owner>/<service>`), tag = SHA du commit.
4. Réécriture des références d'image dans les manifests, puis validation hors-ligne (`kubeconform`) contre le schéma Kubernetes.

Le déploiement effectif reste une étape **manuelle** (`kubectl apply -f k8s/`) : un runner GitHub-hosted ne peut pas atteindre un cluster Minikube local.

## Observabilité

```bash
kubectl port-forward -n monitoring svc/grafana 3000:3000       # http://localhost:3000 (admin/admin)
kubectl port-forward -n monitoring svc/prometheus 9090:9090    # http://localhost:9090/alerts
```

Le dashboard Grafana **« Shop - Vue d'ensemble »** est provisionné automatiquement depuis le dépôt. Trois règles d'alerte Prometheus sont configurées : `TargetDown`, `PodCrashLooping`, `DeploymentReplicasUnavailable` (aucun Alertmanager déployé, voir [Limites connues](#limites-connues)). Les deux API émettent des logs applicatifs structurés en JSON.

## Démo live

`demo.ps1` est un script interactif (chaque étape attend une touche) qui enchaîne, sur un cluster déjà déployé : état global du cluster, sécurité (RBAC/NetworkPolicy/PodSecurity), accès via l'Ingress, autoscaling à froid puis sous charge réelle, résilience (kill de pod), rollout et rollback, dashboard Grafana et alertes Prometheus, logs structurés.

```powershell
.\demo.ps1
```

## Documentation complète

| Document | Contenu |
|---|---|
| [rendu/README.md](rendu/README.md) | Index des livrables remis pour évaluation |
| [documentation-architecture.pdf](rendu/documentation-complete/documentation-architecture.pdf) | Architecture détaillée : diagrammes, composants, réseau, sécurité, CI/CD, observabilité, choix techniques |
| [documentation-exploitation.pdf](rendu/documentation-complete/documentation-exploitation.pdf) | Runbook opérationnel : diagnostic, commandes, procédures (rollback, scale, backup...), scénarios d'incident |

## Limites connues

- **NetworkPolicy non appliquée** par le CNI par défaut de Minikube (correctement définies, actives sur un cluster avec Calico/Cilium ou la plupart des clusters managés).
- **Pas d'Alertmanager** : les alertes Prometheus s'évaluent réellement mais n'envoient aucune notification externe.
- **Pas de tests applicatifs automatisés** : la qualité en CI repose sur le scan d'images Trivy (bloquant), qui satisfait l'exigence du sujet (« lint/test OU scan image »).
- **Historique Prometheus non persistant** (stockage `emptyDir`) et **mot de passe Grafana en clair** dans le manifest — acceptable en contexte pédagogique/local.

Détail complet et justifications dans la [documentation d'architecture](rendu/documentation-complete/documentation-architecture.pdf).

## Équipe

Projet réalisé en groupe de 3 : **Alexandre**, **Guillaume**, **Rémy**.
