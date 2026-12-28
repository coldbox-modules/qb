component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "nested builder snapshots", function() {
            for (
                var mode in [
                    "exists",
                    "nested",
                    "sub",
                    "in",
                    "null",
                    "between",
                    "order",
                    "select",
                    "union",
                    "join"
                ]
            ) {
                it(
                    title = "reuses the existing #mode# snapshot when attaching another level",
                    data = { mode: mode },
                    body = function( data ) {
                        var child = makeChild( data.mode );
                        var owner = newBuilder().from( "accounts" ).whereExists( child );
                        var attached = owner.getWheres()[ 1 ].query;
                        expect( attached ).notToBeSameInstanceAs( child );
                        expect( nestedQuery( attached, data.mode ) ).toBeSameInstanceAs(
                            nestedQuery( child, data.mode )
                        );
                    }
                );

                it(
                    title = "isolates #mode# aliases across the child and two owners",
                    data = { mode: mode },
                    body = function( data ) {
                        var child = makeChild( data.mode );
                        var first = newBuilder().from( "accounts AS a" ).whereExists( child );
                        var second = newBuilder().from( "accounts AS a" ).whereExists( child );
                        var original = first.toSQL();
                        var childSQL = child.toSQL();
                        first.withAlias( "changed" );
                        expect( first.toSQL() ).toInclude( "[changed].[parent_id]" );
                        expect( first.toSQL() ).notToInclude( "[a].[parent_id]" );
                        expect( second.toSQL() ).toBe( original );
                        expect( child.toSQL() ).toBe( childSQL );

                        var firstSQL = first.toSQL();
                        child.withAlias( "renamed" );
                        expect( child.toSQL() ).toInclude( "[renamed].[child_id]" );
                        expect( child.toSQL() ).notToInclude( "[c].[child_id]" );
                        expect( first.toSQL() ).toBe( firstSQL );
                        expect( second.toSQL() ).toBe( original );
                    }
                );
            }

            it( "deep clones nested state and retains snapshot reuse in the copy", function() {
                var child = makeChild( "exists" );
                var original = child.toSQL();
                var copy = child.clone();
                copy.getWheres()[ 1 ].query.where( "extra", 1 );
                expect( child.toSQL() ).toBe( original );
                var attached = newBuilder().whereExists( copy ).getWheres()[ 1 ].query;
                expect( attached.getWheres()[ 1 ].query ).toBeSameInstanceAs( copy.getWheres()[ 1 ].query );
                expect( attached.newQuery().isAttachedSnapshot() ).toBeFalse();
            } );

            it( "deep clones retained subqueries without wheres", function() {
                var child = makeChild( "order" );
                var original = child.toSQL();
                var copy = child.cloneWithoutWheres();
                copy.getOrders()[ 1 ].query.where( "extra", 1 );
                expect( child.toSQL() ).toBe( original );
            } );

            it( "isolates live update builders on attachment and alias changes", function() {
                var live = newBuilder().from( "items" ).select( "c.child_id" );
                var child = newBuilder().from( "children AS c" ).addUpdate( { score: live } );
                var attached = newBuilder().whereExists( child ).getWheres()[ 1 ].query;
                var original = live.toSQL();
                child.withAlias( "renamed" );
                expect( child.getUpdates().score.toSQL() ).toInclude( "[renamed].[child_id]" );
                expect( live.toSQL() ).toBe( original );
                live.where( "extra", 1 );
                expect( attached.getUpdates().score.toSQL() ).toBe( original );
            } );

            it( "rewrites a hoisted CTE independently of its source", function() {
                var child = newBuilder().from( "seed" ).with( "seed", newBuilder().from( "items" ).select( "a.id" ) );
                var owner = newBuilder().from( "accounts AS a" ).whereExists( child );
                var source = child.getCommonTables()[ 1 ].query;
                expect( owner.getCommonTables()[ 1 ].query ).notToBeSameInstanceAs( source );
                owner.withAlias( "changed" );
                expect( owner.getCommonTables()[ 1 ].query.toSQL() ).toInclude( "[changed].[id]" );
                expect( source.toSQL() ).toInclude( "[a].[id]" );
            } );

            it( "preserves SQL and binding order through deeply nested predicates", function() {
                var child = newBuilder().from( "items" ).where( "id", 12 );
                var sql = "SELECT * FROM [items] WHERE [id] = ?";
                for ( var depth = 11; depth >= 1; depth-- ) {
                    child = newBuilder()
                        .from( "items" )
                        .where( "id", depth )
                        .whereExists( child );
                    sql = "SELECT * FROM [items] WHERE [id] = ? AND EXISTS (#sql#)";
                }
                expect( child.toSQL() ).toBe( sql );
                var bindings = child.getBindings();
                expect( bindings ).toHaveLength( 12 );
                for ( var i = 1; i <= 12; i++ ) {
                    expect( bindings[ i ].value ).toBe( i );
                }
            } );
        } );
    }

    private function newBuilder() {
        return new qb.models.Query.QueryBuilder( grammar = new qb.models.Grammars.SqlServerGrammar() );
    }

    private function makeChild( required string mode ) {
        var child = newBuilder().from( "children AS c" );
        var leaf = newBuilder()
            .from( "items" )
            .select( "id" )
            .whereColumn( "c.child_id", "a.parent_id" );
        switch ( arguments.mode ) {
            case "exists":
                return child.whereExists( leaf );
            case "nested":
                return child.whereNested( function( group ) {
                    group.whereColumn( "c.child_id", "a.parent_id" );
                } );
            case "sub":
                return child.where( "id", "=", leaf );
            case "in":
                return child.whereIn( "id", leaf );
            case "null":
                return child.whereNullSub( leaf );
            case "between":
                return child.whereBetween( "id", leaf, leaf );
            case "order":
                return child.orderBySub( leaf );
            case "select":
                return child.subSelect( "score", leaf );
            case "union":
                return child.union( leaf );
            case "join":
                return child.join( "details", function( clause ) {
                    clause.whereExists( leaf );
                } );
        }
    }

    private function nestedQuery( required any builder, required string mode ) {
        switch ( arguments.mode ) {
            case "between":
                return arguments.builder.getWheres()[ 1 ].start;
            case "order":
                return arguments.builder.getOrders()[ 1 ].query;
            case "select":
                return arguments.builder.getColumns()[ 2 ].value;
            case "union":
                return arguments.builder.getUnions()[ 1 ].query;
            case "join":
                return arguments.builder.getJoins()[ 1 ].getWheres()[ 1 ].query;
            default:
                return arguments.builder.getWheres()[ 1 ].query;
        }
    }

}
