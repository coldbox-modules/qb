component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "identifierMode configuration", function() {
            it( "defaults to legacy in module settings and standalone grammars", function() {
                var config = prepareMock( new qb.ModuleConfig() );
                config.configure();
                expect( config.$getProperty( "settings", "variables" ).identifierMode ).toBe( "legacy" );
                var grammar = new qb.models.Grammars.PostgresGrammar();
                expect( grammar.getIdentifierMode() ).toBe( "legacy" );
                expect( grammar.wrapValue( "firstName" ) ).toBeWithCase( """firstName""" );
                expect( grammar.prepareSchemaIdentifierForLookup( "firstName" ) ).toBeWithCase( "firstName" );
                expect( new qb.models.Grammars.DerbyGrammar().wrapValue( "firstName" ) ).toBeWithCase( """firstName""" );
                expect( new qb.models.Grammars.OracleGrammar().wrapValue( "firstName" ) ).toBeWithCase( """FIRSTNAME""" );
            } );

            it( "forwards the module setting before or after lazy discovery", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar();
                var autoDiscover = getMockBox()
                    .createMock( "qb.models.Grammars.AutoDiscover" )
                    .$( "autoDiscoverGrammar", grammar );

                loadModule( autoDiscover, "native" );

                expect( autoDiscover.getIdentifierMode() ).toBe( "native" );
                expect( autoDiscover.$count( "autoDiscoverGrammar" ) ).toBe( 0 );
                expect( autoDiscover.getResolvedGrammar().wrapValue( "firstName" ) ).toBeWithCase( """firstname""" );
                autoDiscover.setIdentifierMode( "legacy" );
                expect( grammar.wrapValue( "firstName" ) ).toBeWithCase( """firstName""" );
                expect( autoDiscover.$count( "autoDiscoverGrammar" ) ).toBe( 1 );
            } );

            it( "validates the mode before changing configuration or resolving a datasource", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                expect( function() {
                    grammar.setIdentifierMode( "lowercase" );
                } ).toThrow( type = "QBInvalidIdentifierMode" );
                expect( grammar.getIdentifierMode() ).toBe( "native" );
                var autoDiscover = new qb.models.Grammars.AutoDiscover();
                expect( function() {
                    autoDiscover.setIdentifierMode( "automatic" );
                } ).toThrow( type = "QBInvalidIdentifierMode" );
                expect( autoDiscover.getIdentifierMode() ).toBe( "legacy" );
            } );

            it( "requires custom grammars to implement the setter only when opting in", function() {
                var customGrammar = {
                    setShouldWrapValues: function() {
                    }
                };
                loadModule( customGrammar, "legacy" );
                expect( function() {
                    loadModule( customGrammar, "native" );
                } ).toThrow( type = "QBUnsupportedIdentifierMode" );
                var autoDiscover = getMockBox()
                    .createMock( "qb.models.Grammars.AutoDiscover" )
                    .$( "autoDiscoverGrammar", customGrammar );
                expect( autoDiscover.getResolvedGrammar() ).toHaveKey( "setShouldWrapValues" );
                expect( function() {
                    autoDiscover.setIdentifierMode( "native" );
                } ).toThrow( type = "QBUnsupportedIdentifierMode" );
                expect( autoDiscover.getIdentifierMode() ).toBe( "legacy" );
            } );

            it( "retains unconditional lowercasing for the published compatibility grammar", function() {
                var grammar = new qb.models.Grammars.PostgresLowercaseGrammar();
                loadModule( grammar, "native" );
                expect( grammar.getIdentifierMode() ).toBe( "legacy" );
                expect( grammar.wrapValue( """firstName""" ) ).toBeWithCase( """firstname""" );
            } );

            it( "respects per-query wrapping overrides and keeps native mode in cloned queries", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                var builder = new qb.models.Query.QueryBuilder( grammar = grammar )
                    .from( "Users" )
                    .select( "firstName" );
                expect(
                    builder
                        .clone()
                        .withoutWrappingValues()
                        .toSQL()
                ).toBeWithCase( "SELECT firstName FROM Users" );
                expect( builder.clone().toSQL() ).toBeWithCase( "SELECT ""firstname"" FROM ""users""" );
                grammar.setShouldWrapValues( false );
                expect( grammar.wrapValue( "firstName" ) ).toBeWithCase( "firstName" );
                expect( grammar.prepareSchemaIdentifierForLookup( "firstName" ) ).toBeWithCase( "firstname" );
            } );

            it( "inherits and restores wrapping across nested compilation and exceptions", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" );
                var builder = new qb.models.Query.QueryBuilder( grammar )
                    .from( "Users AS U" )
                    .select( [ "U.firstName", "U.lastName" ] );

                expect( function() {
                    grammar.withShouldWrapValuesContext( false, function() {
                        expect( builder.toSQL() ).toBeWithCase( "SELECT U.firstName, U.lastName FROM Users AS U" );
                        expect( grammar.compileSelect( builder.clone().withWrappingValues() ) ).toBeWithCase(
                            "SELECT ""u"".""firstname"", ""u"".""lastname"" FROM ""users"" AS ""u"""
                        );
                        expect( grammar.getShouldWrapValues() ).toBeFalse();
                        throw( type = "TestCompilationError" );
                    } );
                } ).toThrow( type = "TestCompilationError" );

                expect( grammar.getShouldWrapValues() ).toBeTrue();
                expect( function() {
                    grammar.popShouldWrapValuesContext();
                } ).toThrow( type = "InvalidState" );
            } );
        } );

        describe( "native dialect rendering", function() {
            it( "folds ordinary names and preserves explicit double quotes for SQL and metadata", function() {
                for (
                    var dialect in [
                        { grammar: new qb.models.Grammars.PostgresGrammar(), expected: "firstname" },
                        { grammar: new qb.models.Grammars.OracleGrammar(), expected: "FIRSTNAME" },
                        { grammar: new qb.models.Grammars.DerbyGrammar(), expected: "FIRSTNAME" },
                        { grammar: new qb.models.Grammars.SQLiteGrammar(), expected: "firstName" },
                        { grammar: new qb.models.Grammars.BaseGrammar(), expected: "firstName" }
                    ]
                ) {
                    var grammar = dialect.grammar.setIdentifierMode( "native" );
                    expect( grammar.wrapValue( "firstName" ) ).toBeWithCase( """#dialect.expected#""" );
                    expect( grammar.prepareSchemaIdentifierForLookup( "firstName" ) ).toBeWithCase( dialect.expected );
                    expect( grammar.wrapValue( """firstName""" ) ).toBeWithCase( """firstName""" );
                    expect( grammar.prepareSchemaIdentifierForLookup( """firstName""" ) ).toBeWithCase( "firstName" );
                    expect( grammar.wrapValue( "*" ) ).toBe( "*" );
                    expect( grammar.wrapValue( """*""" ) ).toBe( """*""" );
                }
            } );

            it( "translates portable SQL Server names and escapes closing brackets exactly once", function() {
                var grammar = new qb.models.Grammars.SqlServerGrammar().setIdentifierMode( "native" );
                expect( grammar.wrapValue( "firstName" ) ).toBeWithCase( "[firstName]" );
                expect( grammar.wrapValue( """firstName""" ) ).toBeWithCase( "[firstName]" );
                expect( grammar.wrapValue( "[a]]b]" ) ).toBe( "[a]]b]" );
                expect( grammar.prepareSchemaIdentifierForLookup( "[a]]b]" ) ).toBe( "a]b" );
                expect( grammar.wrapValue( """a]b""" ) ).toBe( "[a]]b]" );
            } );

            it( "translates portable MySQL names and escapes backticks exactly once", function() {
                var grammar = new qb.models.Grammars.MySQLGrammar().setIdentifierMode( "native" );
                expect( grammar.wrapValue( "firstName" ) ).toBeWithCase( "`firstName`" );
                expect( grammar.wrapValue( """firstName""" ) ).toBeWithCase( "`firstName`" );
                expect( grammar.wrapValue( "`a``b`" ) ).toBe( "`a``b`" );
                expect( grammar.prepareSchemaIdentifierForLookup( "`a``b`" ) ).toBe( "a`b" );
                expect( grammar.wrapValue( """a`b""" ) ).toBe( "`a``b`" );
            } );

            it( "accepts SQLite's alternative delimiters while emitting double quotes", function() {
                var grammar = new qb.models.Grammars.SQLiteGrammar().setIdentifierMode( "native" );
                expect( grammar.wrapValue( "[firstName]" ) ).toBeWithCase( """firstName""" );
                expect( grammar.wrapValue( "`firstName`" ) ).toBeWithCase( """firstName""" );
                expect( grammar.prepareSchemaIdentifierForLookup( "[firstName]" ) ).toBeWithCase( "firstName" );
            } );
        } );
    }

    private void function loadModule( required any grammar, required string identifierMode ) {
        var config = prepareMock( new qb.ModuleConfig() );
        config.configure();
        var settings = config.$getProperty( "settings", "variables" );
        settings.identifierMode = arguments.identifierMode;
        var fakeBinder = {};
        fakeBinder.map = function() {
            return fakeBinder;
        };
        fakeBinder.to = fakeBinder.map;
        fakeBinder.initArg = fakeBinder.map;
        var configuredGrammar = arguments.grammar;
        config.$property( propertyName = "binder", mock = fakeBinder );
        config.$property(
            propertyName = "wirebox",
            mock = {
                getInstance: function() {
                    return configuredGrammar;
                }
            }
        );
        config.onLoad();
    }

}
