# Self-hosting EOJ4

This document records the deployment requirements verified from the current source tree.
It is intentionally conservative: the web application and the judge daemon are separate
services, and a working web process alone does not provide real code judging.

## Current architecture

- Web application: Django 2.2.10, Python 3.7, Jinja2 templates.
- Database: MySQL in the default settings. SQLite is supported by the development
  configuration in [Development.md](Development.md), but should not be assumed to be a
  production database configuration.
- Cache and task queue: Redis; Django Q uses the `default` Redis cache for background
  tasks, while the `judge` cache is used for judge coordination.
- Frontend assets: legacy Node.js 8 / Yarn build in `static/`; the Dockerfile builds
  these assets and installs the Python dependencies.
- Judge service: a separate judge server. The web application sends jobs to the
  configured judge server over HTTP and polls its `/query` and `/query/report`
  endpoints. The judge server is not included in this repository.
- Production static/media delivery: when `DEBUG=False`, Django returns
  `X-Accel-Redirect` headers. A front-end web server (for example, Nginx) must be
  configured with matching internal locations for `static`, `media`, `upload`,
  and `generate`.

## Version constraints in the current source

The checked-in dependency set pins Django 2.2.10 and the Dockerfile uses Python 3.7
and Node.js 8. These are legacy runtime versions. Do not upgrade them independently
without running the application and judge integration tests; framework and dependency
compatibility needs to be handled as a dedicated migration.

The Dockerfile currently builds an image but does not define a startup command or
provide the database, Redis, reverse proxy, or judge daemon. It is therefore not a
complete one-command deployment.

## Required configuration

The settings module reads environment-based configuration only when `USE_ENV` is set.
The relevant variables supported by `eoj3/env_settings.py` include:

| Purpose | Variables |
| --- | --- |
| Django security | `SECRET_KEY`, `DEBUG`, `ALLOWED_HOSTS` |
| Database | `DATABASE_NAME`, `DATABASE_HOST`, `DATABASE_PORT`, `DATABASE_USER`, `DATABASE_PASSWD` |
| Redis | `REDIS_HOST` |
| Storage paths | `REPO_DIR`, `TESTDATA_DIR`, `MEDIA_ROOT`, `UPLOAD_DIR`, `MIRROR_DIR`, `GENERATE_DIR` |
| Email | `EMAIL_HOST`, `EMAIL_USER`, `EMAIL_PASSWD`, `EMAIL_PORT`, `EMAIL_SSD` |
| Background workers | `CLUSTER_WORKER` |
| Admin notifications | `ADMIN_EMAIL`, `ADMIN_NAME` |

For production, set a unique secret key, set `DEBUG=False`, and restrict
`ALLOWED_HOSTS` to the actual hostnames. Do not expose database or Redis ports
publicly.

### Judge server registration

The existing `scripts/add_judge.py` management command reads a comma-separated
`ADD_JUDGE` list. For each judge name, it reads:

- `ADD_JUDGE_<NAME>_IP`
- `ADD_JUDGE_<NAME>_PORT` (defaults to `5000`)
- `ADD_JUDGE_<NAME>_TOKEN`
- `ADD_JUDGE_<NAME>_CONCURRENCY`
- `ADD_JUDGE_<NAME>_MULTIPLIER` (defaults to `1`)
- `ADD_JUDGE_<NAME>_MASTER` (defaults to `False`)

The judge server must be deployed and reachable separately. Use a strong token and
keep the judge service on a private network.

## Development-only behavior

When `DEBUG=True`, the URL configuration exposes mock `/judge`, `/query`, and
`/query/report` endpoints from `tests/views.py`. These are test stubs, not a compiler
or sandbox, and must not be used as a production judge.

## Local development with Docker Compose

A development-only Compose configuration is provided at the repository root in
`docker-compose.yml`. It starts MySQL 5.7, Redis 6, the Django web process, and a
Django Q worker. It publishes the web application on port 8080 and keeps database,
Redis, and application data in named Docker volumes.

From the repository root, run:

```sh
docker compose config
docker compose up --build
```

On the first run, the image build may take some time because the project uses legacy
Node.js 8 and Python 3.7 dependencies. In a second terminal, initialize the database
and create an administrator:

```sh
docker compose exec web python manage.py migrate
docker compose exec web python manage.py createsuperuser
```

Then open http://localhost:8080.

To stop the services, press Ctrl+C and run `docker compose down`. To also erase the
database, Redis data, and uploaded/application data, run
`docker compose down -v`; this is destructive.

This Compose setup is for local development only: it enables `DEBUG=True`, uses
development credentials, and does not include a real judge daemon or production Nginx
configuration. The DEBUG-only mock judge endpoints do not compile or sandbox code.
Do not expose this setup to the public internet.

## Deployment work still required

- [x] Add a Docker Compose local development setup (image build and runtime validation pending).
- [ ] Identify and pin a compatible judge-server implementation/version.
- [ ] Add a production process model for the Django web process and Django Q workers.
- [ ] Add database, Redis, storage, and reverse-proxy orchestration with persistent data.
- [ ] Configure Nginx internal locations to match the application's
      `X-Accel-Redirect` paths.
- [ ] Add health checks, database migration steps, backups, and a deployment smoke test.
- [ ] Review legacy dependencies and security settings before public exposure.

Do not consider the deployment complete until a real C++ submission has been compiled
and judged by the configured judge daemon.
