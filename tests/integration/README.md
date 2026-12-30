# Database integration tests

These specs use real databases. Each runs two checks in native identifier mode. The query builder writes and reads a table created with plain SQL. The schema builder creates a table that plain SQL can write to, then checks the database catalog for its columns.

GitHub Actions runs one Lucee 6 job per database on branch pushes, pull requests from forks, and the weekly schedule. Same-repository pull requests use the checks from the branch push. Releases wait for all six jobs and the CFML engine tests.

## Running locally

Use Java 21, CommandBox, Bash, Docker, curl, jq, and OpenSSL. From the repository root, install the dependencies and run the full suite.

```sh
box install commandbox-cfconfig
box install
box run-script test
```

The runner starts a temporary Lucee server on loopback port 61547. Set `QB_TEST_PORT` to use a different port. PostgreSQL, Oracle, MySQL, and SQL Server run in disposable containers. The SQL Server Developer container uses the amd64 image with `ACCEPT_EULA=Y`. Derby and SQLite run embedded. The runner downloads the needed JDBC drivers and removes its containers and server on exit.

For one database, run `bash tests/run.sh Postgres`. Substitute `Oracle`, `Derby`, `MySQL`, `SqlServer`, or `SQLite` to run another job. Run one command at a time on a shared CommandBox installation. Concurrent server starts can overwrite each other's registry entries. GitHub Actions isolates the jobs on separate runners.

For quick feedback on an existing test server, `box testbox run` runs just the fast suite.

## Using existing datasources

Configure a dedicated test datasource on the CFML server. The account needs to create and drop tables, insert and read rows, and query the catalog. Each case creates a uniquely named `qbId…` table and drops it in a `finally` block. Use a file-backed SQLite datasource so pooled connections share the database.

| Database | Datasource | TestBox bundle |
| --- | --- | --- |
| PostgreSQL | `qb_integration_postgres` | `tests.integration.PostgresSpec` |
| Oracle | `qb_integration_oracle` | `tests.integration.OracleSpec` |
| Derby | `qb_integration_derby` | `tests.integration.DerbySpec` |
| MySQL | `qb_integration_mysql` | `tests.integration.MySQLSpec` |
| SQL Server | `qb_integration_sqlserver` | `tests.integration.SqlServerSpec` |
| SQLite | `qb_integration_sqlite` | `tests.integration.SQLiteSpec` |

With the test server running on port 60298, run one bundle from the repository root.

```sh
box testbox run bundles=tests.integration.PostgresSpec
```

Run all six when all datasources are configured. A missing datasource fails the selected tests.

```sh
box run-script test:integration
```

Add shared cases to [AbstractIntegrationSpec](../resources/AbstractIntegrationSpec.cfc). Each dialect extends it and implements `getDatabase()`. Supply a grammar, datasource name, and a SQL-delimited column distinct from unquoted `siteID`. PostgreSQL, Oracle, and Derby distinguish `siteID` from `"siteID"`. The other fixtures use a period inside a delimited column name to test qualification.
