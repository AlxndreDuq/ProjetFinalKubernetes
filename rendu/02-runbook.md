# Runbook — exploitation

Procédures d'exploitation pour le namespace `projet-final` (application) et `monitoring` (Prometheus/Grafana).

## 1. Diagnostiquer une panne

Démarche générale, dans l'ordre :

```bash
# 1. Vue d'ensemble : quel objet n'est pas en état sain ?
kubectl get all -n projet-final

# 2. Pod en erreur (CrashLoopBackOff, ImagePullBackOff, Pending...) : describe pour voir les events
kubectl describe pod -n projet-final <nom-du-pod>

# 3. Logs du conteneur en cause
kubectl logs -n projet-final <nom-du-pod>
kubectl logs -n projet-final <nom-du-pod> --previous   # si le conteneur a redémarré

# 4. Vérifier les dépendances (ConfigMap/Secret/Service référencés existent-ils ?)
kubectl get configmap,secret -n projet-final
kubectl get endpoints -n projet-final   # un Service sans endpoint = aucun pod ne matche son selector
```

### Symptômes fréquents → causes probables

| Symptôme | Cause probable | Vérification |
|---|---|---|
| `CreateContainerConfigError` | ConfigMap/Secret référencé absent, ou `runAsNonRoot` sans `runAsUser` numérique sur une image avec `USER` nommé | `kubectl describe pod` (section Events) |
| `ImagePullBackOff` | Image inexistante ou tag erroné | `kubectl describe pod`, vérifier `image:` dans le Deployment |
| `CrashLoopBackOff` | Le process plante au démarrage (mauvaise config DB, port déjà utilisé...) | `kubectl logs --previous` |
| Pod `Pending` indéfiniment | Ressources insuffisantes sur le node, ou PVC non bindable | `kubectl describe pod`, `kubectl get pvc -n projet-final` |
| Service inaccessible alors que les pods sont `Running` | NetworkPolicy trop restrictive, ou labels du Service ne matchent pas ceux du pod | `kubectl get endpoints`, `kubectl get networkpolicy -n projet-final` |
| HPA affiche `<unknown>` | `metrics-server` pas encore prêt ou `resources.requests` absente sur le conteneur | `kubectl top pods -n projet-final` |

## 2. Commandes utiles

```bash
# État global
kubectl get all -n projet-final
kubectl get all -n monitoring

# Détail d'un objet (config appliquée + events récents)
kubectl describe pod -n projet-final -l app=frontend
kubectl describe deployment/catalog-api -n projet-final

# Logs
kubectl logs deployment/frontend -n projet-final --tail=100
kubectl logs deployment/catalog-api -n projet-final -f          # suivre en direct

# Utilisation ressources (nécessite metrics-server)
kubectl top pods -n projet-final
kubectl top nodes

# Rollout
kubectl rollout status deployment/frontend -n projet-final
kubectl rollout history deployment/frontend -n projet-final

# Accès direct à un pod pour investigation
kubectl exec -it -n projet-final <pod> -- sh
```

## 3. Procédures

### Rollback

Revenir à la révision précédente d'un Deployment (ex. après un déploiement cassé) :

```bash
kubectl rollout undo deployment/frontend -n projet-final
kubectl rollout status deployment/frontend -n projet-final
```

Revenir à une révision spécifique :
```bash
kubectl rollout history deployment/frontend -n projet-final     # liste les révisions
kubectl rollout undo deployment/frontend -n projet-final --to-revision=<N>
```

### Scale

Manuel (ponctuel, sera repris par le HPA au prochain cycle si les seuils CPU le justifient) :
```bash
kubectl scale deployment/frontend --replicas=3 -n projet-final
kubectl get hpa -n projet-final
```

Ajuster durablement les bornes du HPA : éditer `minReplicas`/`maxReplicas` dans `k8s/hpa.yaml` puis `kubectl apply -f k8s/hpa.yaml`.

### Restart

Forcer un redémarrage de tous les pods d'un Deployment (relit la config, force le re-pull d'image même à tag identique) :
```bash
kubectl rollout restart deployment/catalog-api -n projet-final
```

### Backup de la base de données

```bash
kubectl exec -n projet-final postgres-0 -- pg_dump -U shopuser shopdb > backup.sql
```

Restauration :
```bash
kubectl exec -i -n projet-final postgres-0 -- psql -U shopuser -d shopdb < backup.sql
```

> Le schéma (`products`, `orders`) et les données de départ sont recréés automatiquement par PostgreSQL au premier démarrage sur un volume (PVC) vide, via le script monté dans `/docker-entrypoint-initdb.d` (`k8s/postgres.yaml`). Si le PVC existe déjà (redéploiement), ce script ne se rejoue pas — restaurer un backup si besoin de réinitialiser les données.

## 4. Observabilité en cas d'incident

```bash
# Dashboard Grafana (admin/admin)
kubectl port-forward -n monitoring svc/grafana 3000:3000

# Alertes Prometheus actives
kubectl port-forward -n monitoring svc/prometheus 9090:9090
# puis http://localhost:9090/alerts
```

Trois règles d'alerte sont configurées : `TargetDown` (cible de scraping injoignable), `PodCrashLooping` (>3 redémarrages en 15 min), `DeploymentReplicasUnavailable` (replicas disponibles < replicas voulus pendant 5 min).
