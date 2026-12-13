# Choix d'architecture — verdict-api

## Image de production

J'utilise `python:3.12-slim-trixie` pour garder une image Debian légère et compatible avec les dépendances natives de Python. Le build est multi-étapes : `uv` installe les dépendances de production depuis `uv.lock` dans l'étape `builder`, puis l'image finale ne reçoit que l'environnement virtuel, le code et les données de référence. Les outils de build restent hors de l'image d'exécution.

Le fichier `pyproject.toml` et le lockfile sont copiés avant le code afin de réutiliser le cache Docker lorsque les sources changent. `libgomp1` est installé car ONNX Runtime en a besoin. L'application s'exécute avec l'utilisateur non privilégié `verdict` (UID 10001). L'image expose `/health` avec un `HEALTHCHECK` et lance Uvicorn en forme exec.

`.dockerignore` exclut Git, environnements virtuels, caches, fichiers `.env`, secrets et rapports du contexte de build.

## Compose, réseau et persistance

Compose démarre Qdrant et attend son état sain avant de démarrer l'API. L'image Qdrant est épinglée à `1.20.0`, en cohérence avec la version du client dans `uv.lock`. L'image ne contenant pas `curl`, son contrôle de santé utilise Bash et l'endpoint `/readyz`.

Les tests sont isolés dans leur propre service, derrière le profil `test`, et joignent l'API par son nom de service : `http://api:8000`. Ils attendent que l'API soit saine. `reports/api_test.log` est monté depuis l'hôte pour récupérer le compte rendu.

Le volume `model_cache` conserve le modèle d'embeddings téléchargé. Le volume `qdrant_data` conserve la collection des exemples de référence. Après un cycle arrêt/redémarrage, les journaux ont confirmé que le modèle était réutilisé et que Qdrant rechargeait la collection sans la réindexer.

## Secret

La clé d'API est fournie à Compose par le secret fichier `verdict_api_key`, monté dans `/run/secrets/verdict_api_key`. Elle n'est pas placée dans `.env` ni dans une variable d'environnement en clair. Le fichier réel est ignoré par Git et le contexte Docker; il appartient à l'UID 10001 et a le mode `0400`. Seul le fichier d'exemple et la procédure de génération sont destinés au dépôt.

## Scan Trivy

Le premier scan de l'image Bookworm indiquait 87 vulnérabilités HIGH ou CRITICAL (85 HIGH, 2 CRITICAL). Après mise à niveau des paquets système et passage à Trixie, le scan final indique 47 HIGH et 0 CRITICAL. Le rapport complet est conservé dans `reports/trivy-report.txt`; les constats restants ne sont pas masqués. Ils doivent être réévalués lors des mises à jour de l'image de base.

## Publication

La publication de l'image et son adresse seront ajoutées ici après configuration de GitHub Actions et publication depuis le fork.
