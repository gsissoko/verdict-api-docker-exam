# Choix d’architecture — verdict-api

## Image de production

J’ai choisi `python:3.12-slim-trixie` pour limiter la taille de l’image tout en conservant une base Debian récente. Le Dockerfile comporte plusieurs étapes : `uv` installe les dépendances figées dans `uv.lock`, puis l’image finale reçoit uniquement l’environnement virtuel, le code de l’application et les données de référence. Les outils de construction ne sont pas présents dans l’image finale.

`pyproject.toml` et `uv.lock` sont copiés avant le code afin de profiter du cache Docker lorsque seuls les fichiers de l’application changent. `libgomp1` est installé car ONNX Runtime en a besoin. L’application s’exécute sous l’utilisateur non privilégié `verdict` (UID 10001), expose le port 8000, possède un contrôle de santé sur `/health` et démarre Uvicorn avec une commande exec.

Les dépendances Python sont verrouillées par `uv.lock`. La base Debian utilise un tag de version et ses paquets système sont mis à jour au build pour corriger les vulnérabilités disponibles. Le contenu exact des paquets système peut donc évoluer avec ces mises à jour.

`.dockerignore` exclut Git, les environnements virtuels, les caches, les fichiers `.env`, les secrets et les rapports du contexte de build.

## Compose, réseau et persistance

Compose démarre Qdrant avant l’API et attend que son contrôle de santé soit positif. Qdrant utilise l’image `qdrant/qdrant:v1.20.0`, en cohérence avec la version du client déclarée dans `uv.lock`.

L’image Qdrant ne contient pas `curl`. Son contrôle de santé utilise donc Bash et une requête HTTP vers `/readyz`. L’API et les tests partagent le réseau Compose. Le conteneur de tests contacte l’API par son nom de service, `http://api:8000`, et attend que celle-ci soit saine avant de démarrer.

Le service de tests est derrière le profil `test`. Le volume `model_cache` conserve le modèle d’embeddings téléchargé; le volume `qdrant_data` conserve la collection des exemples de référence. Les essais de redémarrage ont confirmé que le modèle était réutilisé et que Qdrant rechargeait la collection sans la réindexer.

Le rapport des tests est écrit dans `reports/api_test.log`, un dossier monté depuis l’hôte. Le script `setup.sh` vérifie la configuration locale, construit les images, lance les tests et arrête les conteneurs sans supprimer les volumes.

## Secret

La clé d’API locale est stockée dans `secrets/verdict_api_key` et transmise à l’application par le secret Compose `verdict_api_key`, monté dans `/run/secrets/verdict_api_key`. Elle n’est pas placée dans `.env` ni dans une variable d’environnement en clair.

Le fichier réel est ignoré par Git et exclu du contexte de build. Sur la VM, il appartient à l’UID 10001 et possède le mode `0400`. GitHub Actions génère une clé temporaire pour les tests; elle reçoit le mode `0444`, car le runner ne permet pas de modifier son propriétaire. Cette clé ne sert qu’à l’exécution temporaire du job et n’est ni affichée ni publiée.

## Tests

La stack Compose a exécuté les sept tests d’intégration depuis un conteneur séparé, en passant par le réseau Docker. Les sept tests ont réussi. Le rapport correspondant est fourni dans `reports/api_test.log`.

## Scan Trivy

Le premier scan de l’image basée sur Bookworm indiquait 87 vulnérabilités HIGH ou CRITICAL (85 HIGH et 2 CRITICAL). Après mise à niveau des paquets système et passage à Trixie, le scan final indique 47 HIGH et 0 CRITICAL.

Les vulnérabilités restantes sont conservées dans `reports/trivy-report.txt`; elles ne sont pas masquées. Elles devront être réévaluées lors des mises à jour de l’image de base et des paquets système.

## Publication

L’image de production est publiée publiquement sur GitHub Container Registry :

[`ghcr.io/gsissoko/verdict-api:main`](https://github.com/gsissoko/verdict-api/pkgs/container/verdict-api)

Le workflow [Test and publish verdict-api](https://github.com/gsissoko/verdict-api-docker-exam/actions) exécute les tests avant de publier l’image. Il utilise `GITHUB_TOKEN` avec le droit `packages: write`; aucun jeton de registre n’est stocké dans le dépôt. Un téléchargement anonyme de `ghcr.io/gsissoko/verdict-api:main` depuis la VM a réussi.
