component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "caller-owned query inputs", function() {
            for (
                var mode in [
                    "whereRaw",
                    "where",
                    "selectRaw",
                    "havingRaw",
                    "orderByRaw",
                    "fromRaw",
                    "joinRaw",
                    "having",
                    "raw",
                    "expression",
                    "addBindings",
                    "whereInBulk",
                    "json"
                ]
            ) {
                it(
                    title = "keeps #mode# independent of caller mutations",
                    data = { mode: mode },
                    body = function( data ) {
                        var ids = [ 1, 2 ];
                        var paramValue = { value: ids, list: true, cfsqltype: "INTEGER" };
                        var params = [ paramValue ];
                        var child = newBuilder().from( "items" );
                        var segments = [ "ids" ];
                        switch ( data.mode ) {
                            case "whereRaw":
                                child.whereRaw( "id IN (?)", params );
                                break;
                            case "where":
                                child.where( "id", paramValue );
                                break;
                            case "selectRaw":
                                child.selectRaw( "? AS id", params );
                                break;
                            case "havingRaw":
                                child.havingRaw( "id IN (?)", params );
                                break;
                            case "orderByRaw":
                                child.orderByRaw( "FIELD(id, ?)", params );
                                break;
                            case "fromRaw":
                                child.fromRaw( "(SELECT ? AS id) items", params );
                                break;
                            case "joinRaw":
                                child.joinRaw( "details", function( join ) {
                                    join.whereRaw( "details.id IN (?)", params );
                                } );
                                break;
                            case "having":
                                child.having( "id", "=", paramValue );
                                break;
                            case "raw":
                                child.select( child.raw( "? AS id", params ) );
                                break;
                            case "expression":
                                child.select( new qb.models.Query.Expression( "? AS id", params ) );
                                break;
                            case "addBindings":
                                child.addBindings( params );
                                break;
                            case "whereInBulk":
                                child.whereInBulk( "id", ids, "INTEGER" );
                                break;
                            case "json":
                                child.whereJsonContains( "details", segments, ids );
                                break;
                        }
                        var owner = newBuilder().from( "accounts" ).whereExists( child );
                        var derived = newBuilder().fromSub( "derived", child );
                        var sql = owner.toSQL();
                        var bindings = deserializeJSON( serializeJSON( owner.getBindings() ) );
                        expect( owner.getBindings() ).toHaveLength( 1 );
                        ids.append( 3 );
                        segments.append( "changed" );
                        paramValue.value = [ 9 ];
                        params.clear();
                        expect( owner.toSQL() ).toBe( sql );
                        expect( owner.getBindings() ).toBe( bindings );
                        expect( derived.getBindings() ).toBe( bindings );
                    }
                );
            }

            it( "owns nested containers and preserves sparse slots, nulls and Java dates", function() {
                var child = newBuilder();
                var stamp = createObject( "java", "java.util.Date" ).init();
                var entries = [ { stamp: stamp, ids: [ 1 ], isExpression: false } ];
                entries[ 3 ] = javacast( "null", "" );
                entries[ 4 ] = "last";
                var binding = child
                    .getUtils()
                    .extractBinding( { value: entries, cfsqltype: "OTHER" }, child.getGrammar() );
                entries[ 1 ].ids.append( 2 );
                expect( binding.value[ 1 ].ids ).toBe( [ 1 ] );
                expect( binding.value[ 1 ].stamp ).toBeSameInstanceAs( stamp );
                expect( binding.value ).toHaveLength( 4 );
                expect( !arrayIsDefined( binding.value, 2 ) || isNull( binding.value[ 2 ] ) ).toBeTrue();
                expect( !arrayIsDefined( binding.value, 3 ) || isNull( binding.value[ 3 ] ) ).toBeTrue();
                expect( binding.value[ 4 ] ).toBe( "last" );
            } );

            it( "keeps binary and XML parameter values intact through extraction and cloning", function() {
                var blob = toBinary( "AAEC/w==" );
                var xmlValue = xmlParse( "<root><item>1</item></root>" );
                var child = newBuilder()
                    .from( "items" )
                    .where( "content", { value: blob, cfsqltype: "BLOB" } )
                    .where( "document", { value: xmlValue, cfsqltype: "SQLXML" } );
                child.addBindings( { value: blob, cfsqltype: "BLOB" } );
                var owner = newBuilder().from( "accounts" ).whereExists( child );
                for (
                    var query in [
                        child,
                        child.clone(),
                        owner,
                        owner.clone()
                    ]
                ) {
                    var bindings = query.getBindings();
                    expect( bindings ).toHaveLength( 3 );
                    expect( isBinary( bindings[ 1 ].value ) ).toBeTrue();
                    expect( toBase64( bindings[ 1 ].value ) ).toBe( "AAEC/w==" );
                    expect( isXMLNode( bindings[ 2 ].value ) ).toBeTrue();
                    expect( isBinary( bindings[ 3 ].value ) ).toBeTrue();
                }
                child.withAlias( "renamed" );
                expect( isBinary( child.getBindings()[ 1 ].value ) ).toBeTrue();
                expect( isBinary( child.getWheres()[ 1 ].value.value ) ).toBeTrue();
            } );

            it( "isolates typed columns and mutable expressions after attachment", function() {
                var column = { type: "simple", value: "id" };
                var child = newBuilder().from( "items" ).select( [ column ] );
                var expr = child.raw( "score" );
                child
                    .where( expr, ">", 1 )
                    .whereBetween( "id", expr, expr )
                    .having( expr )
                    .orderBy( expr );
                var owner = newBuilder().from( "accounts" ).whereExists( child );
                var sql = owner.toSQL();
                var bindings = deserializeJSON( serializeJSON( owner.getBindings() ) );
                column.value = "changed";
                expr.setSQL( "changed" );
                expr.setBindings( [ 9 ] );
                expect( owner.toSQL() ).toBe( sql );
                expect( owner.getBindings() ).toBe( bindings );
            } );
        } );
    }

    private any function newBuilder() {
        return new qb.models.Query.QueryBuilder( grammar = new qb.models.Grammars.PostgresGrammar() );
    }

}
