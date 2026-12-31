#!/usr/bin/env bash
# With no arguments, run the full suite. CI passes one database per job.
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/qb-tests.XXXXXXXX")
name=$(basename "$work")
port=${QB_TEST_PORT:-61547}
password="Qb1$(openssl rand -hex 14)"

cleanup() {
    if [[ -f "$work/server.json" ]]; then
        # A loopback-only test server never needs to edit the system hosts file.
        BOX_CONFIG_MODULESEXCLUDE='["commandbox-hostupdater"]' box server forget name="$name" --force || true
    fi
    for file in "$work"/*.cid; do
        docker rm --force --volumes "$(cat "$file")" >/dev/null || true
    done
    rm -rf "$work"
}
trap cleanup EXIT

# Lucee includes the PostgreSQL, MySQL and SQL Server drivers.
mkdir "$work/lib"
driver() {
    curl --fail --silent --show-error --location --retry 3 \
        "https://repo.maven.apache.org/maven2/$1.jar" -o "$work/lib/${1##*/}.jar"
}

start_database() {
    local db_port=$1 check=$2 id
    shift 2
    id=$(docker run -d --cidfile "$work/$db_port.cid" -p "127.0.0.1::$db_port" --health-cmd "$check" \
        --health-interval 3s --health-timeout 5s --health-retries 60 "$@")
    address=$(docker port "$id" "$db_port/tcp")
}

configure_database() {
    local database=$1 jdbc class username="" address
    echo "Setting up $database"
    case "$database" in
        Postgres)
            start_database 5432 'pg_isready -h 127.0.0.1 -U postgres -d qb' \
                -e POSTGRES_DB=qb -e POSTGRES_PASSWORD="$password" postgres:17-alpine
            class=org.postgresql.Driver
            jdbc="jdbc:postgresql://$address/qb"
            username=postgres
            ;;
        MySQL)
            start_database 3306 'mysqladmin ping -h 127.0.0.1 --silent' \
                -e MYSQL_DATABASE=qb -e MYSQL_ROOT_PASSWORD="$password" mysql:8.0
            class=com.mysql.cj.jdbc.Driver
            jdbc="jdbc:mysql://$address/qb?useSSL=false&allowPublicKeyRetrieval=true"
            username=root
            ;;
        SqlServer)
            # Expand the password inside the container's health check.
            # shellcheck disable=SC2016
            start_database 1433 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U sa -b -Q "SELECT 1"' \
                --platform linux/amd64 -e ACCEPT_EULA=Y -e MSSQL_PID=Developer \
                -e MSSQL_SA_PASSWORD="$password" mcr.microsoft.com/mssql/server:2022-latest
            class=com.microsoft.sqlserver.jdbc.SQLServerDriver
            jdbc="jdbc:sqlserver://$address;databaseName=tempdb;encrypt=true;trustServerCertificate=true"
            username=sa
            ;;
        Oracle)
            start_database 1521 'healthcheck.sh' -e ORACLE_PASSWORD="$password" \
                -e APP_USER=qbtest -e APP_USER_PASSWORD="$password" gvenzl/oracle-free:23-slim-faststart
            driver com/oracle/database/jdbc/ojdbc11/23.6.0.24.10/ojdbc11-23.6.0.24.10
            class=oracle.jdbc.OracleDriver
            jdbc="jdbc:oracle:thin:@//$address/FREEPDB1"
            username=qbtest
            ;;
        Derby)
            for jar in derby derbyshared derbytools; do
                driver "org/apache/derby/$jar/10.17.1.0/$jar-10.17.1.0"
            done
            class=org.apache.derby.jdbc.EmbeddedDriver
            jdbc="jdbc:derby:memory:qb;create=true"
            ;;
        SQLite)
            driver org/xerial/sqlite-jdbc/3.49.1.0/sqlite-jdbc-3.49.1.0
            class=org.sqlite.JDBC
            jdbc="jdbc:sqlite:$work/qb.sqlite"
            ;;
        *)
            echo "Unknown database: $database" >&2
            exit 1
            ;;
    esac
    jq -n --arg db "$database" --arg class "$class" --arg jdbc "$jdbc" \
        --arg user "$username" --arg password "$password" \
        '{("qb_integration_" + ($db | ascii_downcase)): ({class: $class, database: "qb", dsn: $jdbc, connectionString: $jdbc}
        + (if $user == "" then {} else {username: $user, password: $password} end))}' >> "$work/datasources.json"
}

if [[ $# == 0 ]]; then
    for spec in tests/integration/*Spec.cfc; do
        configure_database "$(basename "$spec" Spec.cfc)"
    done
elif [[ $# == 1 ]]; then
    configure_database "$1"
else
    echo "Usage: $0 [database]" >&2
    exit 1
fi

jq -s '{datasources: add}' "$work/datasources.json" > "$work/cfconfig.json"
jq -n --arg name "$name" --arg dir "$work" --arg root "$PWD" --argjson port "$port" '{
    name: $name, openBrowser: false,
    app: {cfengine: "lucee@6", serverHomeDirectory: ($dir + "/lucee"), libDirs: ($dir + "/lib")},
    cfconfig: {file: ($dir + "/cfconfig.json")},
    jvm: {args: ("-Dderby.system.home=" + $dir)},
    web: {webroot: $root, host: "127.0.0.1", http: {port: $port}}
}' > "$work/server.json"
box server start serverConfigFile="$work/server.json" --noSaveSettings

for file in "$work"/*.cid; do
    id=$(cat "$file")
    while true; do
        case $(docker inspect --format '{{.State.Running}}:{{.State.Health.Status}}' "$id") in
            true:healthy) break ;;
            true:starting) sleep 2 ;;
            *) echo "Database failed to start: $id" >&2; exit 1 ;;
        esac
    done
done

runner="http://127.0.0.1:$port/tests/runner.cfm"
if [[ $# == 0 ]]; then
    box testbox run runner="$runner"
    box testbox run runner="$runner" directory=tests.integration
else
    box testbox run runner="$runner" bundles="tests.integration.${1}Spec"
fi
