# Projet final — Microservices on Kubernetes

## Architecture

Cette démo déploie une application web simple composée de :
- un frontend Nginx
- deux APIs Node.js (catalogue et commandes)
- une base de données PostgreSQL

Le trafic passe par un Ingress Nginx exposé localement via Minikube.

## Prérequis

- Docker
- Minikube
- kubectl

## Démarrage rapide

```bash
minikube start --driver=docker --cpus=2 --memory=4096 --addons=ingress,metrics-server

# k8s/secret.yaml n'est pas versionné (voir k8s/secret.yaml.example) : le créer avant le premier déploiement
cp k8s/secret.yaml.example k8s/secret.yaml
# éditer k8s/secret.yaml pour y mettre un vrai mot de passe si besoin

kubectl apply -f k8s/
```

## Vérification

```bash
kubectl get all -n projet-final
kubectl get ingress -n projet-final
```

## Points clés

- Namespace dédié : projet-final
- ConfigMap et Secret pour la configuration
- StatefulSet + PVC pour PostgreSQL
- HPA sur le frontend
- Probes de readiness/liveness



# reste a faire
- La base de donnée ne sert à rien donc la connecter avec les api pour que se soit réél
- faire un dashboard grafana
- faire le systeme d'alerting
- faire les test + inclure les test dans pipeline
- faire un deploiement avec un container registry 
- mettre à jour le script de demo ?
- preparer la soutenance