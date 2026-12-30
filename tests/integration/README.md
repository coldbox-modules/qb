# Database integration tests

These specs use real databases. Each runs two checks in native identifier mode. The query builder writes and reads a table created with plain SQL. The schema builder creates a table that plain SQL can write to, then checks the database catalog for its columns.

Configure a dedicated test datasource on the CFML server for each database you want to run. The account needs to create and drop tables, insert and read rows, and query the catalog. Each case creates a uniquely named `qbId…` table and drops it in a `finally` block. Use a file-backed SQLite datasource so pooled connections share the database.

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
