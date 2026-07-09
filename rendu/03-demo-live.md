# Démo live — guide et script conseillé

Le script exécutable est [`demo.ps1`](../demo.ps1) (PowerShell, interactif : chaque étape attend une touche avant de continuer, pour laisser le temps de commenter à l'oral). Ce document décrit son déroulé et ce que chaque étape prouve, en lien avec les preuves de démo attendues par le sujet.

## Prérequis avant la soutenance

Le cluster doit déjà tourner (`setup-local.ps1` puis `kubectl get pods -n projet-final` doit montrer 4 pods `Running`). Lancer ensuite, dans un terminal PowerShell :

```powershell
.\demo.ps1
```

## Déroulé (10 étapes)

| # | Étape | Ce qui est montré | Preuve attendue (sujet) |
|---|---|---|---|
| 1 | État global du cluster | `kubectl get all -n projet-final` + `monitoring` | `kubectl get all -n <ns>` |
| 2 | Sécurité | ServiceAccounts dédiés, NetworkPolicy, `securityContext` non-root | RBAC / PodSecurity |
| 3 | Application réelle | `/api/catalog` et `/api/orders` lus depuis PostgreSQL (pas de données en dur) | Base de données fonctionnelle |
| 4 | Ingress | Ressource affichée **et** accès réel à travers le controller Ingress (`Host: microservices.local`) | Afficher l'Ingress et accéder au frontend |
| 5 | Autoscaling — repos | Les 3 HPA (`frontend`, `catalog-api`, `orders-api`) à l'état de repos | — |
| 6 | Autoscaling — charge | Génération de charge réelle contre `catalog-api`, scale-up 1→3 replicas observé en direct | Monter la charge et montrer le HPA scaler |
| 7 | Résilience | Suppression d'un pod frontend, recréation automatique (self-healing) | Kill de pod, service toujours disponible |
| 8 | Rollout & rollback | Déploiement d'une image invalide (échec visible), puis rollback vers la version fonctionnelle | Montrer un rollout + rollback |
| 9 | Observabilité | Dashboard Grafana provisionné + alertes Prometheus actives | Dashboard / métriques pertinentes |
| 10 | Logs | Logs structurés JSON de `catalog-api` | Logs |

## Points à savoir expliquer si le jury pose la question

- **Étape 4 (Ingress)** : sous Windows avec le driver Docker de Minikube, l'IP du node n'est pas routable directement depuis l'hôte — `minikube service ingress-nginx-controller --url` fournit un tunnel équivalent qui passe réellement par le controller Ingress (contrairement à un simple `port-forward` vers le Service `frontend`, qui contournerait l'Ingress).
- **Étape 6 (HPA)** : le scale-up prend 1 à 3 minutes (le temps que `metrics-server` détecte la hausse de CPU et que le HPA dépasse le seuil de 50%) — normal que le script attende un peu.
- **Étape 8 (rollback)** : le "mauvais" déploiement utilise un tag d'image volontairement inexistant (`frontend:does-not-exist`) pour provoquer un `ImagePullBackOff` visible, sans risque puisque immédiatement corrigé par le rollback.
- **NetworkPolicy (étape 2)** : les règles sont correctement définies (modèle zero-trust) mais Minikube, démarré sans `--cni=calico`, n'a pas de moteur d'enforcement par défaut — elles seraient actives sur un cluster avec Calico/Cilium ou la plupart des clusters managés. Vérifié en conditions réelles pendant le développement, assumé et documenté (voir [01-architecture-et-deploiement.md](01-architecture-et-deploiement.md) section 6).
- **Alerting (étape 9)** : les règles Prometheus évaluent réellement (visibles `firing`/`pending` dans `/alerts`), mais aucun Alertmanager n'est déployé — donc pas de notification externe envoyée, limite assumée.

## CI/CD (hors script local)

Non démontré via `kubectl` mais consultable dans l'onglet **Actions** du dépôt GitHub : à chaque push sur `main`, le pipeline build les 3 images, les scanne (Trivy, bloquant sur vulnérabilités HIGH/CRITICAL), les pousse vers GHCR taguées par commit, puis déploie sur le cluster cible.
