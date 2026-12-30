/**
 * One timing sample, in microseconds per operation. No database is needed.
 * Call run() with separately configured grammars, alternating variants and
 * discarding warm-up runs before comparing medians. No CI time assertions.
 */
component {

    public struct function run( required any grammar ) {
        var dialect = arguments.grammar;
        var builder = new qb.models.Query.QueryBuilder( grammar = dialect );
        var schema = new qb.models.Schema.SchemaBuilder( dialect );
        var wideColumns = [];
        for ( var i = 1; i <= 40; i++ ) {
            wideColumns.append( "u.columnName" & i );
        }
        var buildQuery = () => builder
            .newQuery()
            .from( "users" )
            .select( [ "users.id", "users.firstName" ] )
            .where( "id", 4 );
        var simple = buildQuery();
        var wide = builder
            .newQuery()
            .from( "users AS u" )
            .select( wideColumns );
        var joined = builder
            .newQuery()
            .from( "users AS u" )
            .join(
                "accounts AS a",
                "u.accountId",
                "=",
                "a.id"
            )
            .join(
                "profiles AS p",
                "p.userID",
                "=",
                "u.id"
            )
            .select( [ "u.firstName AS userName", "a.accountName", "p.profileId" ] )
            .where( "p.active", 1 );
        var nested = builder
            .newQuery()
            .with( "userList", simple )
            .from( "userList" )
            .select( "firstName" );
        var rows = [];
        for ( var i = 1; i <= 12; i++ ) {
            rows.append( { "userId": i, "email": "a@b", "firstName": "Al" } );
        }
        var defineTable = function( table ) {
            table.increments( "userId" );
            table.string( "firstName" );
            table.string( "lastName" );
            table.index( [ "lastName", "firstName" ] );
        };
        return {
            "wrap": measure( 3000, () => dialect.wrapValue( "firstName" ) ),
            "qualified": measure( 1000, () => dialect.wrapColumn( { type: "simple", value: "users.firstName" } ) ),
            "build": measure( 150, () => buildQuery().toSQL() ),
            "simple": measure( 400, () => simple.toSQL() ),
            "wide": measure( 70, () => wide.toSQL() ),
            "join": measure( 100, () => joined.toSQL() ),
            "cte": measure( 120, () => nested.toSQL() ),
            "insert": measure( 25, () => builder
                .newQuery()
                .from( "users" )
                .insert( rows, {}, true ) ),
            "quoted": measure( 300, () => dialect.wrapColumn( { type: "simple", value: "users.""firstName"" AS ""Alias""" } ) ),
            "schema": measure( 40, () => schema.create( "users", defineTable, {}, false ).toSQL() )
        };
    }

    private numeric function measure( required numeric iterations, required any operation ) {
        var clock = createObject( "java", "java.lang.System" );
        var started = clock.nanoTime();
        for ( var i = 1; i <= arguments.iterations; i++ ) {
            arguments.operation();
        }
        return ( clock.nanoTime() - started ) / arguments.iterations / 1000;
    }

}
