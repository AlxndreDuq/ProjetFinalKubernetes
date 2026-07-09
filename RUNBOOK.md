# Runbook de fonctionnement

## Diagnostic rapide

```bash
kubectl get all -n projet-final
kubectl describe pod -n projet-final -l app=frontend
kubectl logs deployment/frontend -n projet-final --tail=100
```

## Alerting / dashboard

```bash
kubectl port-forward -n monitoring svc/prometheus 9090:9090   # puis http://localhost:9090/alerts
kubectl port-forward -n monitoring svc/grafana 3000:3000      # puis http://localhost:3000 (admin/admin), dashboard "Shop - Vue d'ensemble"
```

## Rollback

```bash
kubectl rollout undo deployment/frontend -n projet-final
kubectl rollout status deployment/frontend -n projet-final
```

## Scale

```bash
kubectl scale deployment/frontend --replicas=3 -n projet-final
kubectl get hpa -n projet-final
```

## Redémarrage

```bash
kubectl rollout restart deployment/catalog-api -n projet-final
```

## Backup de la base de données

```bash
kubectl exec -n projet-final postgres-0 -- pg_dump -U shopuser shopdb > backup.sql
```
