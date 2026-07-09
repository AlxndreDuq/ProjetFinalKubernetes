# Livrables — Projet final Kubernetes

Index des documents rendus pour l'évaluation, conformément à la section "Livrables à rendre" du sujet ([../Project.md](../Project.md)).

| Livrable attendu | Document |
|---|---|
| 2. README et docs (architecture, prérequis, déploiement, choix techniques, limites) | [01-architecture-et-deploiement.md](01-architecture-et-deploiement.md) |
| 3. Runbook (diagnostic, commandes, procédures) | [02-runbook.md](02-runbook.md) |
| 4. Démo live (script de démo conseillé) | [03-demo-live.md](03-demo-live.md) |

## 1. Repo Git

Ce dépôt contient :
- [`k8s/`](../k8s/) — l'ensemble des manifests Kubernetes (namespaces, Deployments, StatefulSet, Services, Ingress, HPA, ConfigMap/Secret, NetworkPolicy, RBAC, stack de monitoring)
- [`README.md`](../README.md) — quickstart du dépôt
- [`.github/workflows/ci-cd.yml`](../.github/workflows/ci-cd.yml) — pipeline CI/CD (build, scan de vulnérabilités, push registry, déploiement)
- [`app/`](../app/) — code source des 3 services (frontend, catalog-api, orders-api)
- [`demo.ps1`](../demo.ps1) — script de démo interactif (voir [03-demo-live.md](03-demo-live.md))
- [`setup-local.ps1`](../setup-local.ps1) — script de déploiement local complet (premier démarrage)

## Convention

Les 4 documents ci-dessus sont ceux remis pour évaluation. Le dossier [`../docs/`](../docs/) (non versionné, `.gitignore`) contient des notes de travail plus détaillées et informelles utilisées pendant le développement — pas destiné à la remise, mais peut servir de référence complémentaire si besoin de creuser un point précis.
