# PGLOADER
`pgloader` is a standalone tool and is not installed inside the official postgres-18 container image. Instead of running it via docker exec, run the official `dimitri/pgloader` Docker image as a temporary container and mount your .load file into it.

## How to Run It

Use `run --rm` instead of up so it executes once, streams the progress to your terminal, and removes the temporary container automatically when finished:

```bash
docker compose run --rm pgloader
```

- **--network host**: Allows the temporary pgloader container to reach both your mysql-8 container (on localhost:3306) and your postgres-18 container (on localhost:5432) assuming both ports are mapped to your host. (Note: On macOS or Windows Docker Desktop, replace --network host and use host.docker.internal instead of localhost inside migrate-chalkboard.load.)
- **-v "$(pwd)":/data**: Mounts your current local directory into /data inside the container so pgloader can read migrate-chalkboard.load.
- **--rm**: Automatically deletes the pgloader container once the migration finishes.
- **Linux vs. macOS/Windows**: network_mode: host works natively on Linux (including Podman/Docker) when migrate-chalkboard.load points to localhost or 127.0.0.1. If you are running this on macOS or Windows, remove network_mode: host and use host.docker.internal as the hostname in your .load file instead.
- **File Path**: Make sure migrate.load sits directly next to this docker-compose.yml file, as .:/data mounts the current folder into /data.


> (Note: Since your error shows crun, you appear to be running Podman or a rootless container runtime on Linux—this exact command works identically if docker is aliased to podman.)
