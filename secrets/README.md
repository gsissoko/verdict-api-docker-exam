# Local API key

Never commit `verdict_api_key`; Git ignores it.

Generate a local key from the repository root:

```bash
openssl rand -hex 32 > secrets/verdict_api_key
sudo chown 10001:10001 secrets/verdict_api_key
sudo chmod 0400 secrets/verdict_api_key
```

Compose mounts this file as `/run/secrets/verdict_api_key`. The GitHub Actions test job generates a temporary key for its run; it does not use or publish the local key.
