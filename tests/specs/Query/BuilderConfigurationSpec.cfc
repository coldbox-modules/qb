component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "new query configuration", function() {
            it( "inherits settings while keeping query state and options independent", function() {
                var parent = new qb.models.Query.QueryBuilder();
                var formatter = ( name ) => "u.#name#";
                var source = new qb.models.Query.QueryBuilder(
                    grammar = new qb.models.Grammars.SqlServerGrammar(),
                    parentQuery = parent,
                    defaultOptions = { timeout: 12 },
                    columnFormatter = formatter,
                    preventDuplicateJoins = true,
                    validateOperatorsAndCombinators = false,
                    validateDuplicateSelectColumns = true,
                    validateQueryExecuteReturnType = true,
                    collectQueryLog = false
                ).from( "users AS u" )
                    .where( "id", 1 )
                    .withoutWrappingValues();
                var child = source.newQuery();
                expect( child.getGrammar() ).toBeSameInstanceAs( source.getGrammar() );
                expect( child.getUtils() ).toBeSameInstanceAs( source.getUtils() );
                expect( child.getPaginationCollector() ).toBeSameInstanceAs( source.getPaginationCollector() );
                expect( child.getParentQuery() ).toBeSameInstanceAs( parent );
                expect( child.getPreventDuplicateJoins() ).toBeTrue();
                expect( child.getCollectQueryLog() ).toBeFalse();
                expect( child.getShouldWrapValues() ).toBeFalse();
                expect( child.getBindings() ).toBeEmpty();
                expect(
                    child
                        .from( "users AS u" )
                        .select( "name" )
                        .toSQL()
                ).toBe( "SELECT u.name FROM users AS u" );
                expect( child.getDefaultOptions().timeout ).toBe( 12 );
                child.mergeDefaultOptions( { timeout: 42 } );
                expect( source.getDefaultOptions().timeout ).toBe( 12 );
                expect(
                    source
                        .withWrappingValues()
                        .newQuery()
                        .getShouldWrapValues()
                ).toBeTrue();
            } );

            it( "preserves unset options and the default column formatter", function() {
                var source = new qb.models.Query.QueryBuilder(
                    paginationCollector = javacast( "null", "" ),
                    columnFormatter = javacast( "null", "" ),
                    parentQuery = javacast( "null", "" )
                );
                var child = source.newQuery();
                expect( isNull( child.getPaginationCollector() ) ).toBe( isNull( source.getPaginationCollector() ) );
                expect( isNull( child.getParentQuery() ) ).toBeTrue();
                expect( isNull( child.getShouldWrapValues() ) ).toBeTrue();
                expect( child.applyColumnFormatter( "id" ) ).toBe( "id" );
            } );

            it( "honors overridden configuration getters including a null formatter", function() {
                var source = new tests.resources.CustomConfigurationBuilder();
                var child = source.newQuery();
                expect( child.getPreventDuplicateJoins() ).toBeTrue();
                expect( child.applyColumnFormatter( "id" ) ).toBe( "id" );
            } );
        } );

        describe( "shared query collaborators", function() {
            it( "shares instances per utility even when its subclass skips super.init()", function() {
                var utils = new tests.resources.CustomQueryUtils();
                var first = new qb.models.Query.QueryBuilder( utils = utils );
                var second = first.newQuery();
                expect( first.getQueryExecutor() ).toBeSameInstanceAs( second.getQueryExecutor() );
                expect( first.getQueryValidator() ).toBeSameInstanceAs( second.getQueryValidator() );
                var other = new qb.models.Query.QueryBuilder();
                expect( first.getQueryExecutor() ).notToBeSameInstanceAs( other.getQueryExecutor() );
            } );

            it( "keys shared validators by all three validation settings", function() {
                var source = new qb.models.Query.QueryBuilder();
                var original = source.getQueryValidator();
                var relaxed = source.newQuery().setValidateOperatorsAndCombinators( false );
                var unique = source.newQuery().setValidateDuplicateSelectColumns( true );
                var strict = source.newQuery().setValidateQueryExecuteReturnType( true );
                expect( relaxed.getQueryValidator().getValidateOperatorsAndCombinators() ).toBeFalse();
                expect( unique.getQueryValidator().getValidateDuplicateSelectColumns() ).toBeTrue();
                expect( strict.getQueryValidator().getValidateQueryExecuteReturnType() ).toBeTrue();
                expect( original.getValidateOperatorsAndCombinators() ).toBeTrue();
                expect( original.getValidateDuplicateSelectColumns() ).toBeFalse();
                expect( original.getValidateQueryExecuteReturnType() ).toBeFalse();
                relaxed.setValidateOperatorsAndCombinators( true );
                expect( relaxed.getQueryValidator() ).toBeSameInstanceAs( original );
            } );
        } );
    }

}
