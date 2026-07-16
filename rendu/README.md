# Livrables — Projet final Kubernetes

Index des documents rendus pour l'évaluation, conformément à la section "Livrables à rendre" du sujet ([../Project.md](../Project.md)).

| Livrable attendu | Document |
|---|---|
| 2. README et docs (architecture, prérequis, déploiement, choix techniques, limites) | [documentation-complete/documentation-architecture.pdf](documentation-complete/documentation-architecture.pdf) |
| 3. Runbook (diagnostic, commandes, procédures) | [documentation-complete/documentation-exploitation.pdf](documentation-complete/documentation-exploitation.pdf) |
| 4. Démo live (script de démo conseillé) | [`../demo.ps1`](../demo.ps1) — script interactif, exécuté en soutenance |

## 1. Repo Git

Ce dépôt contient :
- [`k8s/`](../k8s/) — l'ensemble des manifests Kubernetes (namespaces, Deployments, StatefulSet, Services, Ingress, HPA, ConfigMap/Secret, NetworkPolicy, RBAC, stack de monitoring)
- [`README.md`](../README.md) — présentation complète du projet et quickstart
- [`.github/workflows/ci-cd.yml`](../.github/workflows/ci-cd.yml) — pipeline CI/CD (build, scan de vulnérabilités, push registry, déploiement)
- [`app/`](../app/) — code source des 3 services (frontend, catalog-api, orders-api)
- [`demo.ps1`](../demo.ps1) — script de démo interactif
- [`setup-local.ps1`](../setup-local.ps1) — script de déploiement local complet (premier démarrage)

## Convention

Les deux PDF de [`documentation-complete/`](documentation-complete/) et le script [`../demo.ps1`](../demo.ps1) sont ce qui est remis pour évaluation. Le dossier [`../docs/`](../docs/) (non versionné, `.gitignore`) contient des notes de travail plus détaillées et informelles utilisées pendant le développement — pas destiné à la remise, mais peut servir de référence complémentaire si besoin de creuser un point précis.
