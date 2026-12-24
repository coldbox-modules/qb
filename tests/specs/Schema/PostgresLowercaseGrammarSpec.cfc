component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "PostgresLowercaseGrammar", function() {
            it( "lowercases and quotes table, column and alias names in a query", function() {
                var builder = getQueryBuilder();

                builder
                    .from( "Users AS U" )
                    .select( [ "U.firstName", "LastName AS surName" ] )
                    .where( "U.userID", "=", 1 );

                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT ""u"".""firstname"", ""lastname"" AS ""surname"" FROM ""users"" AS ""u"" WHERE ""u"".""userid"" = ?"
                );
            } );

            it( "leaves the star wildcard alone", function() {
                var builder = getQueryBuilder();

                builder.from( "Users" ).select( "Users.*" );

                expect( builder.toSQL() ).toBeWithCase( "SELECT ""users"".* FROM ""users""" );
            } );

            it( "lowercases an identifier that arrives already quoted", function() {
                expect( getGrammar().wrapValue( """FK_siteID""" ) ).toBeWithCase( """fk_siteid""" );
            } );

            it( "does not touch an empty value", function() {
                expect( getGrammar().wrapValue( "" ) ).toBeWithCase( "" );
            } );

            it( "creates tables, columns, keys and indexes in lowercase", function() {
                var statements = getSchemaBuilder()
                    .create(
                        "cb_Comment",
                        function( table ) {
                            table.increments( "commentID" );
                            table
                                .unsignedInteger( "FK_siteID" )
                                .references( "siteID" )
                                .onTable( "cb_Site" );
                            table.string( "authorEmail" ).unique();
                            table.index( [ "FK_siteID", "authorEmail" ], "idx_Comment_Site" );
                        },
                        {},
                        false
                    )
                    .toSQL();

                expect( statements ).toBeArray();
                expect( statements[ 1 ] ).toBeWithCase(
                    "CREATE TABLE ""cb_comment"" (""commentid"" SERIAL NOT NULL, ""fk_siteid"" INTEGER NOT NULL, ""authoremail"" VARCHAR(255) NOT NULL UNIQUE, CONSTRAINT ""pk_cb_comment_commentid"" PRIMARY KEY (""commentid""), CONSTRAINT ""fk_cb_comment_fk_siteid"" FOREIGN KEY (""fk_siteid"") REFERENCES ""cb_site"" (""siteid"") ON UPDATE NO ACTION ON DELETE NO ACTION)"
                );
                expect( statements[ 2 ] ).toBeWithCase(
                    "CREATE INDEX ""idx_comment_site"" ON ""cb_comment"" (""fk_siteid"", ""authoremail"")"
                );
            } );

            it( "lowercases a column added to an existing table", function() {
                var statements = getSchemaBuilder()
                    .alter(
                        "cb_Entry",
                        function( table ) {
                            table.addColumn( table.string( "isPublished" ) );
                        },
                        {},
                        false
                    )
                    .toSQL();

                expect( statements ).toBe( [ "ALTER TABLE ""cb_entry"" ADD COLUMN ""ispublished"" VARCHAR(255) NOT NULL" ] );
            } );

            it( "lowercases the identifiers bound to the catalog lookups", function() {
                expect( getGrammar().prepareSchemaIdentifierForLookup( "cb_Site" ) ).toBeWithCase( "cb_site" );
            } );

            it( "looks up an existing table with its lowercase name", function() {
                var mockGrammar = getMockBox()
                    .createMock( "qb.models.Grammars.PostgresLowercaseGrammar" )
                    .init( getMockBox().createMock( "qb.models.Query.QueryUtils" ) );
                mockGrammar.$( "runQuery" ).$results( queryNew( "one", "integer", [ { one: 1 } ] ) );

                var found = new qb.models.Schema.SchemaBuilder( mockGrammar ).hasTable( "cb_Site" );

                expect( found ).toBeTrue();
                expect( mockGrammar.$callLog().runQuery[ 1 ][ 2 ] ).toBe( [ "cb_site" ] );
            } );

            it( "looks up an existing column with its lowercase table and column names", function() {
                var mockGrammar = getMockBox()
                    .createMock( "qb.models.Grammars.PostgresLowercaseGrammar" )
                    .init( getMockBox().createMock( "qb.models.Query.QueryUtils" ) );
                mockGrammar.$( "runQuery" ).$results( queryNew( "one", "integer", [ { one: 1 } ] ) );

                var found = new qb.models.Schema.SchemaBuilder( mockGrammar ).hasColumn( "cb_Site", "FK_siteID" );

                expect( found ).toBeTrue();
                expect( mockGrammar.$callLog().runQuery[ 1 ][ 2 ] ).toBe( [ "cb_site", "fk_siteid" ] );
            } );

            it( "keeps the regular PostgresGrammar case sensitive", function() {
                var builder = new qb.models.Query.QueryBuilder( grammar = new qb.models.Grammars.PostgresGrammar() );

                builder.from( "Users" ).select( "firstName" );

                expect( builder.toSQL() ).toBeWithCase( "SELECT ""firstName"" FROM ""Users""" );
            } );
        } );
    }

    private function getGrammar() {
        return new qb.models.Grammars.PostgresLowercaseGrammar();
    }

    private function getQueryBuilder() {
        return new qb.models.Query.QueryBuilder( grammar = getGrammar() );
    }

    private function getSchemaBuilder() {
        return new qb.models.Schema.SchemaBuilder( getGrammar() );
    }

}
