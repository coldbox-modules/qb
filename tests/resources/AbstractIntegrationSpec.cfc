/**
 * Live database contract. Each dialect supplies a grammar, a dedicated
 * datasource and a delimited column distinct from the unquoted siteID.
 */
component extends="testbox.system.BaseSpec" {

    function run() {
        var database = getDatabase();
        var grammar = database.grammar.setIdentifierMode( "native" );
        var options = { datasource: database.datasource };
        var quotedColumn = database.quotedColumn;

        describe( "#database.datasource# native identifiers", function() {
            it( "writes and reads a table created with plain SQL", function() {
                var tableName = uniqueTableName();
                queryExecute( "CREATE TABLE #tableName# (siteID INTEGER, #quotedColumn# INTEGER)", [], options );
                try {
                    var builder = new qb.models.Query.QueryBuilder( grammar = grammar, defaultOptions = options );
                    var row = { "siteID": 11 };
                    row[ quotedColumn ] = 29;
                    builder.from( tableName ).insert( row );

                    var rows = builder
                        .newQuery()
                        .from( "#tableName# AS t" )
                        .select( [ "t.siteID AS ordinaryValue", "t.#quotedColumn# AS quotedValue" ] )
                        .where( "t.siteID", 11 )
                        .get();

                    expect( rows ).toHaveLength( 1 );
                    expect( rows[ 1 ].ordinaryValue ).toBe( 11 );
                    expect( rows[ 1 ].quotedValue ).toBe( 29 );
                } finally {
                    queryExecute( "DROP TABLE #tableName#", [], options );
                }
            } );

            it( "creates columns that plain SQL and catalog lookups can both resolve", function() {
                var tableName = uniqueTableName();
                var schema = new qb.models.Schema.SchemaBuilder( grammar = grammar, defaultOptions = options );
                schema.create( tableName, function( table ) {
                    table.integer( "siteID" );
                    table.integer( quotedColumn );
                } );
                try {
                    queryExecute( "INSERT INTO #tableName# (siteID, #quotedColumn#) VALUES (11, 29)", [], options );
                    expect( schema.hasTable( tableName ) ).toBeTrue();
                    expect( schema.hasColumn( tableName, "siteID" ) ).toBeTrue();
                    expect( schema.hasColumn( tableName, quotedColumn ) ).toBeTrue();
                    expect( schema.hasColumn( tableName, "missingColumn" ) ).toBeFalse();
                } finally {
                    schema.drop( tableName );
                }
            } );
        } );
    }

    private string function uniqueTableName() {
        return "qbId" & left( replace( createUUID(), "-", "", "all" ), 16 );
    }

    private struct function getDatabase() {
        throw( "Must be implemented in a subclass" );
    }

}
