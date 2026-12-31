component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "native identifier input", function() {
            it( "matches PostgreSQL UTF-8 folding for queries and catalog bindings", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                var name = chr( 196 ) & "BC";
                expect( grammar.wrapValue( name ) ).toBeWithCase( """" & chr( 196 ) & "bc""" );
                expect( grammar.prepareSchemaIdentifierForLookup( name ) ).toBeWithCase( chr( 196 ) & "bc" );
            } );

            it( "preserves an explicit alias while folding the source column", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                var builder = new qb.models.Query.QueryBuilder( grammar );
                expect(
                    builder
                        .from( "Users" )
                        .select( "firstName AS ""firstName"", ""externalID""" )
                        .toSQL()
                ).toBeWithCase( "SELECT ""firstname"" AS ""firstName"", ""externalID"" FROM ""users""" );
            } );

            it( "keeps a wildcard distinct from a column named star", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                expect(
                    new qb.models.Query.QueryBuilder( grammar )
                        .from( "Users U" )
                        .select( "U.*, U.""*""" )
                        .toSQL()
                ).toBeWithCase( "SELECT ""u"".*, ""u"".""*"" FROM ""users"" AS ""u""" );
            } );

            it( "respects quoted periods, commas and escaped quotes in every qualified component", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                var sql = new qb.models.Query.QueryBuilder( grammar )
                    .from( "Sales.""Q1.""""Orders"" AS ""My Orders""" )
                    .select( """My Orders"".""first""""Name, AS x"" AS ""a.b"", ""O'Brien""" )
                    .toSQL();
                expect( sql ).toBeWithCase(
                    "SELECT ""My Orders"".""first""""Name, AS x"" AS ""a.b"", ""O'Brien"" FROM ""sales"".""Q1.""""Orders"" AS ""My Orders"""
                );
                expect( grammar.prepareSchemaIdentifierForLookup( """Q1.""""Orders""" ) ).toBeWithCase( "Q1.""Orders" );
            } );

            it( "handles explicit table names and aliases with prefixes and dialect delimiters", function() {
                var grammar = new qb.models.Grammars.MySQLGrammar().setIdentifierMode( "native" );
                grammar.setTablePrefix( "app_" );
                expect( grammar.wrapTable( "Tenant.`Order.List` AS ""My Alias""" ) ).toBeWithCase( "`Tenant`.`app_Order.List` AS `app_My Alias`" );
                expect( grammar.wrapTable( "Tenant.`Order.List` AS ""My Alias""", false ) ).toBeWithCase( "`Tenant`.`app_Order.List`" );
            } );

            it( "rejects malformed and unsupported delimiters instead of treating them as SQL", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                for (
                    var invalidName in [
                        """open",
                        """""",
                        """a""b""",
                        """a""""",
                        "[Name]",
                        "`Name`",
                        "user.""unfinished",
                        "name AS 'alias'"
                    ]
                ) {
                    expect( function() {
                        new qb.models.Query.QueryBuilder( grammar )
                            .from( "Users" )
                            .select( invalidName )
                            .toSQL();
                    } ).toThrow( type = "QBInvalidIdentifier" );
                }
            } );

            it( "keeps legacy mode unchanged after a standalone grammar switches back", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar();
                var original = grammar.wrapValue( "'firstName'" );
                grammar.setIdentifierMode( "native" );
                expect( function() {
                    grammar.wrapValue( "'firstName'" );
                } ).toThrow( type = "QBInvalidIdentifier" );
                grammar.setIdentifierMode( "legacy" );
                expect( grammar.wrapValue( "'firstName'" ) ).toBeWithCase( original );
                expect( grammar.wrapTable( "Users" ) ).toBeWithCase( """Users""" );
            } );

            it( "keeps the physical spellings apart when aliases contain periods", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                expect( grammar.extractAlias( { type: "simple", value: "U.""First.Name""" } ) ).toBeWithCase( """First.Name""" );
                expect( grammar.extractAlias( { type: "simple", value: "U.""First.Name"" AS ""X AS Y""" } ) ).toBeWithCase( """X AS Y""" );
                expect( grammar.qualifyObjectNameForTable( """My.Schema"".""My.Table""", """idx.MyTable""" ) ).toBeWithCase( """My.Schema"".""idx.MyTable""" );
            } );
        } );
    }

}
