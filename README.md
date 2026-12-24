# Wikinside

This project gathers important metrics about Wikimedia project revisions made at various WMCZ events.

Wikinside has two parts:

- **Backend** (repository root, code in `src/`): a Spring Boot application. It stores data in MariaDB, fetches data from the Wikimedia APIs and serves a JSON API under `/api`.
- **Frontend** (`quasar/`): a Vue 3 and Quasar single-page application that uses the backend API.

The production instance runs at https://wikinside.wmcloud.org. For how it is deployed, see [Wikinside/tech on Wikitech](https://wikitech.wikimedia.org/wiki/User:AutumnFeather/Wikinside/tech#Production_deployment).

## Running the development environment

In development, the database and the backend run in Docker. The frontend runs directly on your machine, in the Quasar dev server:

| Component          | Runs in                    | URL                         |
|--------------------|----------------------------|-----------------------------|
| Database (MariaDB) | Docker, `db` service       | not exposed to the host     |
| Backend            | Docker, `backend` service  | http://localhost:8070/api   |
| Frontend           | Quasar dev server          | http://localhost:9000       |

In short: create `.env`, register an OAuth consumer, run `docker compose up --build`, then run `npx quasar dev` in `quasar/`. The sections below explain each step.

### Prerequisites

- Docker with the Compose plugin (`docker compose`)
- Node.js 18 and npm
- A Wikimedia account, to register an OAuth consumer and to log in

### Configuration

After cloning the repository, copy `.env.example` to `.env` and fill out the values:

- `DATABASE_USERNAME`, `DATABASE_PASSWORD`, `DATABASE_ROOT_PASSWORD`: can be anything, but do not change them once the database has been created.
- `METAWIKI_KEY`, `METAWIKI_SECRET`: OAuth client key and secret, see [OAuth credentials](#oauth-credentials) below.
- `BACKEND_URL`: URL where the backend is reachable, without a trailing slash and without `/api`. For local development, use `http://localhost:8070`.
- `DEFAULT_LOCALE`: default frontend language, either `cs-CZ` or `en-US`.
- `TEMP_SUB`: comma-separated list of global user IDs of people allowed to log in. Put your own ID here, otherwise you will not be able to log in. You can find your global user ID at `https://meta.wikimedia.org/w/api.php?action=query&meta=globaluserinfo&guiuser=<your username>` (the `id` field).

Keep comments in `.env` on their own lines; a comment after a value may become part of the value.

Both the backend and the frontend read this file. The backend reads it when its container is created. The frontend reads it when the dev server starts.

### OAuth credentials

Register an OAuth consumer at https://meta.wikimedia.org/wiki/Special:OAuthConsumerRegistration (Wikimedia account required):

- Choose OAuth 2.0.
- Use `http://localhost:8070/api/login/oauth2/code/metawiki` as the callback URL (in general, `BACKEND_URL/api/login/oauth2/code/metawiki`).
- Limit the project to metawiki.
- Keep "Client is confidential" checked.
- Request only "User identity verification only" – no other grants are needed, and this keeps the consumer automatically approved.

Once received, store the client application key as `METAWIKI_KEY` and the client application secret as `METAWIKI_SECRET` in your `.env`.

### Start the backend

In the root folder of the repository, run:

```sh
docker compose up --build
```

This builds the backend image from your working copy, starts MariaDB, waits until it is healthy, and then starts the backend. The API is available at http://localhost:8070/api (port 8080 inside the container).

Always pass `--build`. `docker-compose.yml` names the image `ghcr.io/wmcz/wikinside:latest`, which is also the name of the production image. Without `--build`, Compose uses whatever image has that name on your machine, or downloads the published one from GitHub, and your local changes are not included.

The database is stored in the `db-data` Docker volume. Restarting, rebuilding and `docker compose down` do not clear it; see [Everyday commands](#everyday-commands) to reset it.

### Start the frontend

In a second terminal, run:

```sh
cd quasar
npm ci
npx quasar dev
```

The dev server starts on port 9000 and reloads the page when you change frontend code. It queries `BACKEND_URL/api`. Restart the dev server after changing `.env`.

Open the frontend at `http://localhost:9000`, not `http://127.0.0.1:9000`. Login relies on the backend's session cookie, which only works when the frontend and `BACKEND_URL` use the same hostname.

### Log in

Click **login** in the top bar. Meta-Wiki asks you to authorize your OAuth consumer and then sends you back to the frontend.

If login fails with `user not authorized to access`, your global user ID is not in `TEMP_SUB`. Add it to `.env` and recreate the backend container with `docker compose up -d backend`.

### Everyday commands

Run these in the root folder of the repository:

| Task                                              | Command                                                                                     |
|---------------------------------------------------|---------------------------------------------------------------------------------------------|
| Rebuild and restart the backend after a change    | `docker compose up --build -d backend`                                                      |
| Apply a changed `.env` to the backend             | `docker compose up -d backend` (`docker compose restart` keeps the old values)              |
| Follow the backend logs                           | `docker compose logs -f backend`                                                            |
| Open a MariaDB shell                              | `docker compose exec db sh -c 'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" metrics'`    |
| Stop everything and keep the database             | `docker compose down`                                                                       |
| Stop everything and delete the database           | `docker compose down -v`                                                                    |

Hibernate creates and updates the database schema when the backend starts (`spring.jpa.hibernate.ddl-auto=update`). There are no migration scripts.

### Tests and linting

Run the backend tests in the same JDK image that the `Dockerfile` builds with:

```sh
docker run --rm -v "$PWD":/app -v wikinside-gradle:/root/.gradle -w /app eclipse-temurin:18-jdk ./gradlew --no-daemon test
```

The tests use an in-memory HSQLDB database, so they need neither the `db` service nor `.env`. The `wikinside-gradle` volume keeps Gradle and the downloaded dependencies between runs. The test report is in `build/reports/tests/test/index.html`.

The frontend has no tests. To lint it, run `npm run lint` in `quasar/`.
