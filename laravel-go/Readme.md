# Larael Go version

## Required Linux Host Configuration on Postgres

By default, PostgreSQL on Linux only listens to 127.0.0.1 and blocks Docker bridge IPs. Ensure these three settings are active on your host:
1. postgresql.conf — Allow connections from the Docker network:
```ini
listen_addresses = 'localhost, 172.17.0.1' # Or '*' to listen on all interfaces
```
2. pg_hba.conf — Permit authentication from Docker's subnet (172.16.0.0/12 covers all default Compose networks):
```text
host    all             all             172.16.0.0/12           scram-sha-256
```
3. Firewall (ufw / firewalld) — If a firewall is active on your Linux machine, allow port 5432 from the Docker interface (docker0 or br-*):
```bash
sudo ufw allow in on docker0 to any port 5432 proto tcp
```
After updating those files, restart PostgreSQL on your host (sudo systemctl restart postgresql) and launch your containers (`docker compose up -d --build`).
If you run into connection errors or need adjustments, let me know:
- Redis setup (whether you also want to use a host-installed Redis instead of the container)
- Linux distribution (Ubuntu/Debian vs. RHEL/Fedora, so I can give exact file paths for pg_hba.conf)
- SSL requirements (if your host Postgres enforces SSL connections)

