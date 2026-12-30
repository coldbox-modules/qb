component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "native schema identifiers", function() {
            it( "keeps delimited names intact and folds ordinary components in DDL and lookups", function() {
                var grammar = nativeGrammar( "Postgres" );
                var schema = new qb.models.Schema.SchemaBuilder( grammar ).setDefaultSchema( "TenantA" );
                var statements = schema
                    .create(
                        """Sales.Q1""",
                        function( table ) {
                            table.increments( """Order.ID""" );
                            table
                                .integer( "siteID" )
                                .references( """siteID""" )
                                .onTable( """Site.List""" );
                            table.index( [ """Order.ID""", "siteID" ] );
                        },
                        {},
                        false
                    )
                    .toSQL();

                expect( statements[ 1 ] ).toBeWithCase(
                    "CREATE TABLE ""tenanta"".""Sales.Q1"" (""Order.ID"" SERIAL NOT NULL, ""siteid"" INTEGER NOT NULL, CONSTRAINT ""pk_Sales.Q1_Order.ID"" PRIMARY KEY (""Order.ID""), CONSTRAINT ""fk_Sales.Q1_siteid"" FOREIGN KEY (""siteid"") REFERENCES ""tenanta"".""Site.List"" (""siteID"") ON UPDATE NO ACTION ON DELETE NO ACTION)"
                );
                expect( statements[ 2 ] ).toBeWithCase(
                    "CREATE INDEX ""idx_Sales.Q1_Order.ID_siteid"" ON ""tenanta"".""Sales.Q1"" (""Order.ID"", ""siteid"")"
                );

                grammar.$( "runQuery", queryNew( "" ) );
                schema.hasTable( """Sales.Q1""" );
                schema.hasColumn( """Other.Schema"".""Sales.Q1""", """Order.ID""" );
                schema.hasColumn( "MixedTable", "siteID" );
                var calls = grammar.$callLog().runQuery;
                expect( calls[ 1 ][ 2 ].toList() ).toBeWithCase( "Sales.Q1,tenanta" );
                expect( calls[ 2 ][ 2 ].toList() ).toBeWithCase( "Sales.Q1,Order.ID,Other.Schema" );
                expect( calls[ 3 ][ 2 ].toList() ).toBeWithCase( "mixedtable,siteid,tenanta" );
            } );

            it( "applies a table prefix to the physical name and never to system catalogs", function() {
                var grammar = nativeGrammar( "Postgres" );
                grammar.setTablePrefix( "qb_" );
                grammar.$( "runQuery", queryNew( "" ) );
                var schema = new qb.models.Schema.SchemaBuilder( grammar );
                schema.hasColumn( "MySchema.""User.Table""", "FirstName" );
                var lookup = grammar.$callLog().runQuery[ 1 ];
                expect( lookup[ 1 ] ).toInclude( "FROM ""information_schema"".""columns""" );
                expect( lookup[ 2 ].toList() ).toBeWithCase( "qb_User.Table,firstname,myschema" );
            } );

            it( "binds physical names when automatic wrapping is disabled", function() {
                var grammar = nativeGrammar( "Derby" );
                grammar.setShouldWrapValues( false );
                grammar.$( "runQuery", queryNew( "" ) );
                var schema = new qb.models.Schema.SchemaBuilder( grammar );
                schema.hasColumn( "app.""Mixed.Table""", "firstName" );
                expect( grammar.$callLog().runQuery[ 1 ][ 2 ].toList() ).toBeWithCase( "Mixed.Table,FIRSTNAME,APP" );
            } );

            it( "keeps enum and index names within the table schema", function() {
                var schema = new qb.models.Schema.SchemaBuilder( nativeGrammar( "Postgres" ) );
                var statements = schema
                    .create(
                        """App.Schema"".""Sales.Q1""",
                        function( table ) {
                            table.enum( """Order.Status""", [ "New" ] );
                        },
                        {},
                        false
                    )
                    .toSQL();
                expect( statements[ 1 ] ).toBeWithCase( "CREATE TYPE ""App.Schema"".""Order.Status"" AS ENUM ('New')" );
                expect( statements[ 2 ] ).toBeWithCase(
                    "CREATE TABLE ""App.Schema"".""Sales.Q1"" (""Order.Status"" ""App.Schema"".""Order.Status"" NOT NULL)"
                );
                var alterStatements = schema
                    .alter(
                        """App.Schema"".""Sales.Q1""",
                        function( table ) {
                            table.dropIndex( """Index.One""" );
                        },
                        {},
                        false
                    )
                    .toSQL();
                expect( alterStatements[ 1 ] ).toBeWithCase( "DROP INDEX ""App.Schema"".""Index.One""" );
            } );

            it( "matches SQLite identifier case and checks columns in the correct attached database", function() {
                var grammar = nativeGrammar( "SQLite" );
                grammar.$( "runQuery", queryNew( "" ) );
                var schema = new qb.models.Schema.SchemaBuilder( grammar );
                schema.hasTable( "[tenant].[Sales.Q1]" );
                schema.hasColumn( "[tenant].[Sales.Q1]", "`Customer.ID`" );
                var calls = grammar.$callLog().runQuery;
                expect( calls[ 1 ][ 1 ] ).toInclude( """name"" = ? COLLATE NOCASE AND ""schema"" = ? COLLATE NOCASE" );
                expect( calls[ 2 ][ 1 ] ).toInclude( "pragma_table_info(tl.name, tl.schema)" );
                expect( calls[ 2 ][ 1 ] ).toInclude( "ti.""name"" = ? COLLATE NOCASE" );
                expect( calls[ 2 ][ 2 ].toList() ).toBeWithCase( "Sales.Q1,Customer.ID,tenant" );
            } );

            it( "preserves explicit Oracle table and column case in generated sequences and triggers", function() {
                var schema = new qb.models.Schema.SchemaBuilder( nativeGrammar( "Oracle" ) );
                var statements = schema
                    .create(
                        """App.Schema"".""Sales.Q1""",
                        function( table ) {
                            table.increments( """Order.ID""" );
                        },
                        {},
                        false
                    )
                    .toSQL();
                expect( statements[ 2 ] ).toBeWithCase( "CREATE SEQUENCE ""App.Schema"".""SEQ_Sales.Q1""" );
                expect(
                    find(
                        """App.Schema"".""TRG_Sales.Q1"" BEFORE INSERT ON ""App.Schema"".""Sales.Q1""",
                        statements[ 3 ]
                    )
                ).toBeGT( 0 );
                expect( find( "NEW.""Order.ID""", statements[ 3 ] ) ).toBeGT( 0 );
                var drops = schema.drop( """App.Schema"".""Sales.Q1""", {}, false ).toSQL();
                expect( find( "DROP SEQUENCE ""App.Schema"".""SEQ_Sales.Q1""", drops[ 2 ] ) ).toBeGT( 0 );
                expect( find( "DROP TRIGGER ""App.Schema"".""TRG_Sales.Q1""", drops[ 3 ] ) ).toBeGT( 0 );
            } );

            it( "renames a delimited MySQL table in its original schema", function() {
                var schema = new qb.models.Schema.SchemaBuilder( nativeGrammar( "MySQL" ) );
                var statements = schema
                    .rename(
                        "`App.Schema`.`Sales.Q1`",
                        """Sales.Q2""",
                        {},
                        false
                    )
                    .toSQL();
                expect( statements[ 1 ] ).toBeWithCase( "RENAME TABLE `App.Schema`.`Sales.Q1` TO `App.Schema`.`Sales.Q2`" );
            } );

            it( "separates SQL Server qualified source names from physical destination names", function() {
                var schema = new qb.models.Schema.SchemaBuilder( nativeGrammar( "SqlServer" ) );
                var statements = schema
                    .rename(
                        "[App.Schema].[Sales.Q1]",
                        """Sales.Q2""",
                        {},
                        false
                    )
                    .toSQL();
                expect( statements[ 1 ] ).toBeWithCase( "EXEC sp_rename N'[App.Schema].[Sales.Q1]', N'Sales.Q2'" );
            } );
        } );

        describe( "native catalog reset targets", function() {
            it( "quotes physical PostgreSQL names exactly once and scopes routines to the same schema", function() {
                var grammar = nativeGrammar( "Postgres" );
                grammar.setTablePrefix( "qb_" );
                grammar
                    .$( "runQuery" )
                    .$results(
                        queryNew( "table_name", "varchar", [ { table_name: "qb_Case.""One""" } ] ),
                        queryNew( "drop_statement", "varchar", [] )
                    );
                var schema = new qb.models.Schema.SchemaBuilder( grammar );
                var statements = schema.dropAllObjects( {}, false, "AppSchema" );
                expect( statements[ 1 ] ).toBeWithCase( "DROP TABLE ""appschema"".""qb_Case.""""One"""""" CASCADE" );
                expect( grammar.$callLog().runQuery[ 1 ][ 2 ][ 1 ] ).toBeWithCase( "appschema" );
                expect( grammar.$callLog().runQuery[ 2 ][ 2 ][ 1 ] ).toBeWithCase( "appschema" );
            } );

            it( "uses Derby catalog spelling even when a caller normally disables wrapping", function() {
                var grammar = nativeGrammar( "Derby" );
                grammar.$(
                    "runQuery",
                    queryNew(
                        "table_schema,table_name",
                        "varchar,varchar",
                        [ { table_schema: "APP", table_name: "MiX.ed" } ]
                    )
                );
                var schema = new qb.models.Schema.SchemaBuilder( grammar ).withoutWrappingValues();
                var statements = schema.dropAllObjects( {}, false, "app" );
                expect( statements[ 1 ] ).toBeWithCase( "DROP TABLE ""APP"".""MiX.ed""" );
                expect( grammar.$callLog().runQuery[ 1 ][ 2 ][ 1 ] ).toBeWithCase( "APP" );
            } );

            it( "escapes SQL Server brackets and scopes both reset steps to the decoded schema", function() {
                var grammar = nativeGrammar( "SqlServer" );
                grammar.$(
                    "runQuery",
                    queryNew(
                        "table_schema,table_name",
                        "varchar,varchar",
                        [ { table_schema: "Tenant", table_name: "MiX.]ed" } ]
                    )
                );
                var schema = new qb.models.Schema.SchemaBuilder( grammar );
                var statements = schema.dropAllObjects( {}, false, "[Tenant]" );
                expect( statements[ 1 ] ).toInclude( "OBJECT_SCHEMA_NAME(parent_object_id) = N'Tenant'" );
                expect( statements[ 2 ] ).toBeWithCase( "DROP TABLE [Tenant].[MiX.]]ed]" );
                expect( grammar.$callLog().runQuery[ 1 ][ 2 ][ 1 ] ).toBeWithCase( "Tenant" );
            } );

            it( "keeps MySQL backticks and dots in the discovered table name", function() {
                var grammar = nativeGrammar( "MySQL" );
                grammar.$(
                    "runQuery",
                    queryNew(
                        "Tables_in_Tenant,Table_type",
                        "varchar,varchar",
                        [ { Tables_in_Tenant: "MiX.`ed", Table_type: "BASE TABLE" } ]
                    )
                );
                var schema = new qb.models.Schema.SchemaBuilder( grammar );
                var statements = schema.dropAllObjects( {}, false, """Tenant""" );
                expect( statements[ 2 ] ).toBeWithCase( "DROP TABLE `Tenant`.`MiX.``ed`" );
            } );
        } );
    }

    private any function nativeGrammar( required string dialect ) {
        var grammar = getMockBox().createMock( "qb.models.Grammars.#arguments.dialect#Grammar" ).init();
        grammar.setIdentifierMode( "native" );
        return grammar;
    }

}
