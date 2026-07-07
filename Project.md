# Projet final — Clusteurisation de conteneurs

**Concevoir, déployer et opérer une application microservices sur Kubernetes (avec CI/CD, observabilité et HA)**

---

## 1) Contexte & objectif

Vous êtes une équipe “platform” chargée de **mettre en production** une application web découpée en microservices sur un **cluster Kubernetes**.  

Le but est de démontrer que vous savez **concevoir une architecture**, **déployer**, **scaler**, **sécuriser**, **monitorer** et **exploiter** une application dans un cluster.

---

## 2) Travail attendu

### A. Application à créer (minimaliste)

Vous devez déployer une application composée **au minimum** de :

- **1 frontend** (ex: Nginx + page statique, ou React/Vue buildé)
- **2 services backend** (ex: API “catalogue” + API “orders” en Node)
- **1 base de données** (PostgreSQL)

### B. Déploiement Kubernetes

Vous devez fournir des manifests et mettre en œuvre :

- **Namespace dédié** au projet
- **Deployments** pour les services stateless
- **StatefulSet + PVC** (ou autre approche justifiée) pour la base de données
- **Services** (ClusterIP) et exposition externe via **Ingress**
- **ConfigMap + Secret** (gestion propre des variables)
- **Requests/Limits** + stratégie de mise à jour (RollingUpdate)
- **Healthchecks** : liveness + readiness probes

### C. Scalabilité & résilience

- **Horizontal Pod Autoscaler (HPA)** sur au moins 1 service (CPU ou métrique simple)
- Démontrer un scénario de résilience :
    - kill de pod / drain node / redéploiement
    - service toujours disponible (ou indisponibilité expliquée et mesurée)

### D. CI/CD

Une pipeline (GitHub Actions, GitLab CI, etc.) qui :

- build & push des images (registry)
- déploie sur le cluster (kubectl/helm)
- applique un minimum de qualité (lint/test OU scan image)

### E. Observabilité

Mettre en place et démontrer :

- **Logs** (au minimum `kubectl logs` + structuration des logs)
- **Metrics** (au minimum metrics-server + visu ou requêtes)
- **Monitoring** (Prometheus/Grafana)
- **Alerting simple** (même “conceptuel” si pas le temps)

### F. Sécurité

- Service account / RBAC
- Pas de secrets en clair dans Git
- NetworkPolicy, PodSecurity, scan d’images

---

## 3) Contraintes & règles

- Groupe de **3 personnes**
- Tout doit être **reproductible** via une procédure claire
- Dépôt Git obligatoire avec historique (commit par plusieurs membres)

---

## 4) Livrables à rendre

1. **Repo Git** contenant :
    - dossier `k8s/` (manifests) ou `helm/` + README
    - pipeline CI/CD
2. **README et docs** (2–3 pages) :
    - architecture (schéma + explications)
    - prérequis & commandes de déploiement
    - choix techniques et limites
3. **Document “Runbook” (exploitation)** :
    - comment diagnostiquer une panne
    - commandes utiles (logs, describe, rollout, etc.)
    - procédures : rollback, scale, restart, backup (si DB)
4. **Démo live** le jour de la soutenance (script de démo conseillé)

---

## 5) Soutenance (15 min + Q/R 5 min)

### Suggestion de plan

1. **Intro** : objectif et périmètre
2. **Architecture** : composants + flux + choix (Ingress, stockage, etc.)
3. **Déploiement** : manifests/Helm, config/secrets, probes, ressources
4. **Scalabilité & résilience** : HPA + démonstration d’incident
5. **CI/CD** : pipeline, registry, stratégie de déploiement
6. **Observabilité & sécurité** : métriques/logs + RBAC
7. **Bilan** : limites, améliorations, retours d’expérience

### Démo live — exemples de “preuves” attendues

- `kubectl get all -n <ns>`
- afficher l’Ingress et accéder au frontend
- kill un pod et montrer le self-healing
- monter la charge (même artificielle) et montrer HPA qui scale
- montrer un rollout + rollback
- montrer un dashboard ou au minimum des métriques pertinentes

---

## 7) Bonus (pour se démarquer)

- Helm chart + values par environnement
- Stratégie de déploiement blue/green ou canary (même simple)
- Backups/restores DB (job Kubernetes)
- GitOps (ArgoCD/Flux) si vous êtes à l’aise
- Tests de charge + analyse (latence, saturation, scaling)