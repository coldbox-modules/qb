component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "Identifier wrapping", function() {
            it( "ignores a URL parameter named context when the wrapping stack is empty", function() {
                var grammar = new qb.models.Grammars.PostgresGrammar();
                var hadContext = structKeyExists( url, "context" );
                var previousContext = hadContext ? url.context : "";

                try {
                    url.context = "dashboard";

                    expect( grammar.getShouldWrapValues() ).toBeTrue();
                    grammar.setShouldWrapValues( false );
                    var builder = new qb.models.Query.QueryBuilder( grammar )
                        .withWrappingValues()
                        .select( "id" )
                        .from( "users" );

                    expect( builder.toSQL() ).toBe( "SELECT ""id"" FROM ""users""" );
                    expect( grammar.getShouldWrapValues() ).toBeFalse();
                    expect( function() {
                        grammar.popShouldWrapValuesContext();
                    } ).toThrow( type = "InvalidState" );
                    expect( url.context ).toBe( "dashboard" );
                } finally {
                    if ( hadContext ) {
                        url.context = previousContext;
                    } else {
                        structDelete( url, "context" );
                    }
                }
            } );
        } );
    }

}
